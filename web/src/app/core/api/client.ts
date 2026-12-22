// Generated from shared/openapi/our-money.yaml by npm run generate:api.
import { Injectable, inject } from '@angular/core';
import { Transport } from './transport';

export type Currency = string;
export type CategoryType = "income" | "expense";
export type Name = string;
export type RenameRequest = {
  name: Name;
};
export type CreateWalletRequest = {
  name: Name;
  type?: "regular";
  currency: Currency;
};
export type Wallet = {
  id: string;
  name: Name;
  type: "regular";
  currency: Currency;
  balanceMinor: bigint;
  projectedBalanceMinor: bigint;
  transactionCount: number;
};
export type CreateCategoryRequest = {
  name: Name;
  type: CategoryType;
};
export type Category = {
  id: string;
  type: CategoryType;
  name: string | null;
  systemKey: string | null;
};
export type TransactionRequest = {
  walletId: string;
  categoryId: string;
  amountMinor: bigint;
  occurredAt: string;
  localDate: string;
  note?: string | null;
  includeInReports?: boolean;
};
export type Transaction = {
  id: string;
  walletId: string;
  categoryId: string;
  amountMinor: bigint;
  occurredAt: string;
  localDate: string;
  note: string | null;
  includeInReports: boolean;
  currency: Currency;
  type: CategoryType;
};
export type Report = {
  from: string | null;
  to: string | null;
  currency: Currency;
  inflowMinor: bigint;
  outflowMinor: bigint;
  netMinor: bigint;
  categories: Array<CategoryTotal>;
  omittedCurrencies: Array<Currency>;
};
export type CategoryTotal = {
  categoryId: string;
  type: CategoryType;
  amountMinor: bigint;
};
export type Email = string;
export type SignUpRequest = {
  email: Email;
  password: string;
};
export type LoginRequest = {
  email: Email;
  password: string;
};
export type ProblemDetails = {
  type?: string;
  title?: string;
  status: number;
};
export type ValidationProblemDetails = ProblemDetails & {
  errors: Record<string, Array<string>>;
};
export type Session = {
  userId: string;
  tokenType: "Bearer";
  accessToken: string;
  expiresIn: number;
};

@Injectable({ providedIn: 'root' })
export class ApiClient {
  private readonly transport = inject(Transport);

  checkHealth() {
    return this.transport.request<string>('GET', `/health`, {});
  }

  signUp(body: SignUpRequest) {
    return this.transport.request<Session>('POST', `/api/v1/auth/signup`, { body });
  }

  logIn(body: LoginRequest) {
    return this.transport.request<Session>('POST', `/api/v1/auth/login`, { body });
  }

  listWallets(query: { asOf?: string }) {
    return this.transport.request<Array<Wallet>>('GET', `/api/v1/wallets`, { query });
  }

  createWallet(body: CreateWalletRequest) {
    return this.transport.request<Wallet>('POST', `/api/v1/wallets`, { body });
  }

  getWallet(id: string, query: { asOf?: string }) {
    return this.transport.request<Wallet>('GET', `/api/v1/wallets/${encodeURIComponent(id)}`, { query });
  }

  updateWallet(id: string, body: RenameRequest) {
    return this.transport.request<Wallet>('PUT', `/api/v1/wallets/${encodeURIComponent(id)}`, { body });
  }

  deleteWallet(id: string) {
    return this.transport.request<void>('DELETE', `/api/v1/wallets/${encodeURIComponent(id)}`, {});
  }

  listCategories() {
    return this.transport.request<Array<Category>>('GET', `/api/v1/categories`, {});
  }

  createCategory(body: CreateCategoryRequest) {
    return this.transport.request<Category>('POST', `/api/v1/categories`, { body });
  }

  getCategory(id: string) {
    return this.transport.request<Category>('GET', `/api/v1/categories/${encodeURIComponent(id)}`, {});
  }

  updateCategory(id: string, body: RenameRequest) {
    return this.transport.request<Category>('PUT', `/api/v1/categories/${encodeURIComponent(id)}`, { body });
  }

  deleteCategory(id: string) {
    return this.transport.request<void>('DELETE', `/api/v1/categories/${encodeURIComponent(id)}`, {});
  }

  listTransactions(query: { from?: string; to?: string; walletId?: string }) {
    return this.transport.request<Array<Transaction>>('GET', `/api/v1/transactions`, { query });
  }

  createTransaction(body: TransactionRequest) {
    return this.transport.request<Transaction>('POST', `/api/v1/transactions`, { body });
  }

  getTransaction(id: string) {
    return this.transport.request<Transaction>('GET', `/api/v1/transactions/${encodeURIComponent(id)}`, {});
  }

  updateTransaction(id: string, body: TransactionRequest) {
    return this.transport.request<Transaction>('PUT', `/api/v1/transactions/${encodeURIComponent(id)}`, { body });
  }

  deleteTransaction(id: string) {
    return this.transport.request<void>('DELETE', `/api/v1/transactions/${encodeURIComponent(id)}`, {});
  }

  getReport(query: { from?: string; to?: string; walletId?: string; currency?: Currency }) {
    return this.transport.request<Report>('GET', `/api/v1/reports`, { query });
  }
}
