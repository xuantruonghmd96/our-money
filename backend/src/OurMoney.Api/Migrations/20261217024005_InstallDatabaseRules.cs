using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace OurMoney.Api.Migrations
{
    /// <inheritdoc />
    public partial class InstallDatabaseRules : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // EF seeds the shared categories after applying migrations.
            migrationBuilder.Sql("""
                CREATE FUNCTION set_updated_at() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                    NEW.updated_at := clock_timestamp();
                    RETURN NEW;
                END;
                $$;
                CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON users
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at();
                CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON wallets
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at();
                CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON categories
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at();
                CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON transactions
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

                CREATE FUNCTION protect_category_ownership() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                    IF OLD.owner_id IS NULL OR (TG_OP = 'UPDATE' AND NEW.owner_id IS DISTINCT FROM OLD.owner_id) THEN
                        RAISE EXCEPTION 'System categories and category ownership are locked' USING ERRCODE = '23514';
                    END IF;
                    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
                    RETURN NEW;
                END;
                $$;
                CREATE TRIGGER protect_category_ownership BEFORE UPDATE OR DELETE ON categories
                    FOR EACH ROW EXECUTE FUNCTION protect_category_ownership();

                CREATE FUNCTION check_transaction_category() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                    IF NOT EXISTS (
                        SELECT FROM categories WHERE id = NEW.category_id
                            AND (owner_id IS NULL OR owner_id = NEW.owner_id)
                    ) THEN
                        RAISE EXCEPTION 'Invalid transaction category' USING ERRCODE = '23503';
                    END IF;
                    RETURN NEW;
                END;
                $$;
                CREATE TRIGGER check_transaction_category BEFORE INSERT OR UPDATE OF category_id, owner_id ON transactions
                    FOR EACH ROW EXECUTE FUNCTION check_transaction_category();

                -- Live transactions require a live category. Deleted transactions keep only the original ID reference.
                ALTER TABLE categories
                    ADD CONSTRAINT uq_categories_id_is_deleted UNIQUE (id, is_deleted);
                ALTER TABLE transactions
                    ADD COLUMN required_category_is_deleted boolean
                        GENERATED ALWAYS AS (CASE WHEN NOT is_deleted THEN false END) STORED,
                    ADD CONSTRAINT fk_transactions_live_category FOREIGN KEY (category_id, required_category_is_deleted)
                        REFERENCES categories (id, is_deleted);
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                ALTER TABLE transactions
                    DROP CONSTRAINT fk_transactions_live_category,
                    DROP COLUMN required_category_is_deleted;
                ALTER TABLE categories DROP CONSTRAINT uq_categories_id_is_deleted;

                DROP TRIGGER check_transaction_category ON transactions;
                DROP FUNCTION check_transaction_category();
                DROP TRIGGER protect_category_ownership ON categories;
                DROP FUNCTION protect_category_ownership();

                DROP TRIGGER set_updated_at ON transactions;
                DROP TRIGGER set_updated_at ON categories;
                DROP TRIGGER set_updated_at ON wallets;
                DROP TRIGGER set_updated_at ON users;
                DROP FUNCTION set_updated_at();
                """);
        }
    }
}
