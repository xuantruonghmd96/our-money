// Generated from shared/openapi/our-money.yaml by npm run generate:api.
import { Injectable, inject } from '@angular/core';
import { Transport } from './transport';

export type Currency = string;
export type CategoryType = "income" | "expense";
export type Name = string;
export type UpdateCategoryRequest = {
  name?: Name;
  icon?: string | null;
  hiddenFromCreation?: boolean;
  parentId?: string | null;
  walletIds?: Array<string> | null;
};
export type CreateWalletRequest = {
  name: Name;
  type?: "regular" | "credit";
  icon?: string | null;
  creditLimitMinor?: bigint | null;
  openingBalanceMinor?: bigint;
  localDate?: string;
  currency: Currency;
  excludeFromTotal?: boolean;
};
export type UpdateWalletRequest = {
  name: Name;
  icon?: string | null;
  creditLimitMinor?: bigint | null;
  isArchived?: boolean;
  excludeFromTotal?: boolean;
};
export type Wallet = {
  id: string;
  name: Name;
  type: "regular" | "credit";
  icon: string | null;
  isArchived: boolean;
  excludeFromTotal: boolean;
  creditLimitMinor: bigint | null;
  amountOwedMinor: bigint | null;
  availableCreditMinor: bigint | null;
  currency: Currency;
  balanceMinor: bigint;
  projectedBalanceMinor: bigint;
  transactionCount: number;
};
export type CreateCategoryRequest = {
  name: Name;
  icon?: string | null;
  hiddenFromCreation?: boolean;
  parentId?: string | null;
  walletIds?: Array<string> | null;
  type: CategoryType;
};
export type Category = {
  id: string;
  type: "income" | "expense" | "debt";
  name: string | null;
  systemKey: string | null;
  icon: string | null;
  hiddenFromCreation: boolean;
  parentId: string | null;
  walletIds: Array<string> | null;
};
export type MergeCategoryRequest = {
  destinationId: string;
};
export type CategoryImpact = {
  transactionCount: number;
  childCount: number;
  walletIds: Array<string>;
};
export type BalanceRequest = {
  newBalanceMinor: bigint;
  occurredAt: string;
  localDate: string;
};
export type TransferRequest = {
  fromWalletId: string;
  toWalletId: string;
  amountMinor: bigint;
  receivedAmountMinor?: bigint;
  feeMinor?: bigint;
  occurredAt: string;
  localDate: string;
  note?: string | null;
  includeInReports?: boolean;
};
export type ReferenceImpact = {
  transactionCount: number;
  walletIds: Array<string>;
};
export type EventRequest = {
  name: string;
  icon: string;
  startDate?: string | null;
  endDate?: string | null;
  note?: string | null;
};
export type MoneyEvent = {
  id: string;
  name: string;
  icon: string;
  startDate: string | null;
  endDate: string | null;
  note: string | null;
  totals: Array<EventTotal>;
};
export type EventTotal = {
  currency: Currency;
  netMinor: bigint;
};
export type CreateParticipantRequest = {
  name: string;
  avatar?: string | null;
};
export type RenameParticipantRequest = {
  name: string;
};
export type Participant = {
  id: string;
  name: string;
  avatar: string | null;
};
export type ParticipantChoice = {
  id: string;
  name: string;
};
export type TransactionImpact = {
  transactionCount: number;
  walletIds: Array<string>;
  feeWalletId: string | null;
  feeMinor: bigint | null;
  pairedAmountMinor: bigint | null;
};
export type TransactionRequest = {
  walletId: string;
  categoryId: string;
  amountMinor: bigint;
  occurredAt: string;
  localDate: string;
  note?: string | null;
  includeInReports?: boolean;
  participantId?: string | null;
  eventId?: string | null;
  applyToPair?: boolean;
  pairedAmountMinor?: bigint;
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
  type: "income" | "expense" | "debt";
  direction: "inflow" | "outflow";
  reportFlagOverridden: boolean;
  participantId: string | null;
  participantName: string | null;
  eventId: string | null;
  eventName: string | null;
  pairedTransactionId: string | null;
  transferRate: string | null;
};
export type ReportSettings = {
  baseCurrency: Currency;
  weekStartsOn: number;
};
export type DebtTotals = {
  theyOweYouMinor: bigint;
  youOweMinor: bigint;
  netMinor: bigint;
};
export type DebtBalance = {
  participantId: string | null;
  participantName: string | null;
  avatar: string | null;
  balanceMinor: bigint;
  lastLocalDate: string;
  lastCategoryId: string;
};
export type DebtBalances = {
  currency: Currency;
  totals: DebtTotals;
  people: Array<DebtBalance>;
  omittedCurrencies: OmittedCurrencies;
};
export type OmittedCurrencies = Array<Currency>;
export type Report = {
  from: string | null;
  to: string | null;
  currency: Currency;
  inflowMinor: bigint;
  outflowMinor: bigint;
  netMinor: bigint;
  openingBalanceMinor: bigint;
  endingBalanceMinor: bigint;
  netIncomeMinor: bigint;
  categories: Array<CategoryTotal>;
  debt: DebtTotals;
  omittedCurrencies: OmittedCurrencies;
};
export type CategoryTotal = {
  categoryId: string;
  type: CategoryType;
  amountMinor: bigint;
};
export type Email = string;
export type EmailRequest = {
  email: Email;
};
export type LinkRequest = {
  userId: string;
  token: string;
};
export type ResetRequest = LinkRequest & {
  password: string;
};
export type AuthOptions = {
  registrationEnabled: boolean;
  googleClientId: string | null;
};
export type GoogleRequest = {
  idToken: string;
  emailProof?: string;
};
export type VerificationToken = {
  token: string;
};
export type VerifyEmailRequest = VerificationToken & {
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
  email: Email;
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

  authOptions() {
    return this.transport.request<AuthOptions>('GET', `/api/v1/auth/options`, {});
  }

  signUp(body: EmailRequest) {
    return this.transport.request<void>('POST', `/api/v1/auth/signup`, { body });
  }

  logIn(body: LoginRequest) {
    return this.transport.request<Session>('POST', `/api/v1/auth/login`, { body });
  }

  previewVerification(body: VerificationToken) {
    return this.transport.request<EmailRequest>('POST', `/api/v1/auth/verify-email/preview`, { body });
  }

  verifyEmail(body: VerifyEmailRequest) {
    return this.transport.request<Session>('POST', `/api/v1/auth/verify-email`, { body });
  }

  resendVerification(body: EmailRequest) {
    return this.transport.request<void>('POST', `/api/v1/auth/resend-verification`, { body });
  }

  forgotPassword(body: EmailRequest) {
    return this.transport.request<void>('POST', `/api/v1/auth/forgot-password`, { body });
  }

  resetPassword(body: ResetRequest) {
    return this.transport.request<void>('POST', `/api/v1/auth/reset-password`, { body });
  }

  google(body: GoogleRequest) {
    return this.transport.request<Session>('POST', `/api/v1/auth/google`, { body });
  }

  refresh() {
    return this.transport.request<Session>('POST', `/api/v1/auth/refresh`, {});
  }

  logout() {
    return this.transport.request<void>('POST', `/api/v1/auth/logout`, {});
  }

  listIconPacks() {
    return this.transport.request<Array<string>>('GET', `/api/v1/icon-packs`, {});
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

  updateWallet(id: string, body: UpdateWalletRequest) {
    return this.transport.request<Wallet>('PUT', `/api/v1/wallets/${encodeURIComponent(id)}`, { body });
  }

  deleteWallet(id: string) {
    return this.transport.request<void>('DELETE', `/api/v1/wallets/${encodeURIComponent(id)}`, {});
  }

  listCategories(query: { includeDebt?: boolean }) {
    return this.transport.request<Array<Category>>('GET', `/api/v1/categories`, { query });
  }

  createCategory(body: CreateCategoryRequest) {
    return this.transport.request<Category>('POST', `/api/v1/categories`, { body });
  }

  getCategory(id: string) {
    return this.transport.request<Category>('GET', `/api/v1/categories/${encodeURIComponent(id)}`, {});
  }

  updateCategory(id: string, body: UpdateCategoryRequest) {
    return this.transport.request<Category>('PUT', `/api/v1/categories/${encodeURIComponent(id)}`, { body });
  }

  deleteCategory(id: string) {
    return this.transport.request<void>('DELETE', `/api/v1/categories/${encodeURIComponent(id)}`, {});
  }

  getCategoryImpact(id: string) {
    return this.transport.request<CategoryImpact>('GET', `/api/v1/categories/${encodeURIComponent(id)}/impact`, {});
  }

  mergeCategory(id: string, body: MergeCategoryRequest) {
    return this.transport.request<void>('POST', `/api/v1/categories/${encodeURIComponent(id)}/merge`, { body });
  }

  createTransfer(body: TransferRequest) {
    return this.transport.request<Transaction>('POST', `/api/v1/transfers`, { body });
  }

  adjustBalance(id: string, body: BalanceRequest) {
    return this.transport.request<Transaction>('POST', `/api/v1/wallets/${encodeURIComponent(id)}/adjust-balance`, { body });
  }

  listTransactionParticipants() {
    return this.transport.request<Array<ParticipantChoice>>('GET', `/api/v1/transactions/participants`, {});
  }

  getTransactionImpact(id: string, query: { deleting?: boolean }) {
    return this.transport.request<TransactionImpact>('GET', `/api/v1/transactions/${encodeURIComponent(id)}/impact`, { query });
  }

  listEvents() {
    return this.transport.request<Array<MoneyEvent>>('GET', `/api/v1/events`, {});
  }

  createEvent(body: EventRequest) {
    return this.transport.request<MoneyEvent>('POST', `/api/v1/events`, { body });
  }

  getEvent(id: string) {
    return this.transport.request<MoneyEvent>('GET', `/api/v1/events/${encodeURIComponent(id)}`, {});
  }

  updateEvent(id: string, body: EventRequest) {
    return this.transport.request<MoneyEvent>('PUT', `/api/v1/events/${encodeURIComponent(id)}`, { body });
  }

  deleteEvent(id: string) {
    return this.transport.request<void>('DELETE', `/api/v1/events/${encodeURIComponent(id)}`, {});
  }

  getEventImpact(id: string) {
    return this.transport.request<ReferenceImpact>('GET', `/api/v1/events/${encodeURIComponent(id)}/impact`, {});
  }

  listParticipants() {
    return this.transport.request<Array<Participant>>('GET', `/api/v1/participants`, {});
  }

  createParticipant(body: CreateParticipantRequest) {
    return this.transport.request<Participant>('POST', `/api/v1/participants`, { body });
  }

  getParticipant(id: string) {
    return this.transport.request<Participant>('GET', `/api/v1/participants/${encodeURIComponent(id)}`, {});
  }

  updateParticipant(id: string, body: RenameParticipantRequest) {
    return this.transport.request<Participant>('PUT', `/api/v1/participants/${encodeURIComponent(id)}`, { body });
  }

  deleteParticipant(id: string) {
    return this.transport.request<void>('DELETE', `/api/v1/participants/${encodeURIComponent(id)}`, {});
  }

  getParticipantImpact(id: string) {
    return this.transport.request<ReferenceImpact>('GET', `/api/v1/participants/${encodeURIComponent(id)}/impact`, {});
  }

  listTransactions(query: { from?: string; to?: string; walletId?: string; respectWalletExclusions?: boolean }) {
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

  deleteTransaction(id: string, query: { applyToPair?: boolean }) {
    return this.transport.request<void>('DELETE', `/api/v1/transactions/${encodeURIComponent(id)}`, { query });
  }

  getReport(query: { period?: "day" | "week" | "month" | "quarter" | "year" | "custom" | "all" | "future"; anchor?: string; asOf?: string; from?: string; to?: string; walletId?: string; currency?: Currency }) {
    return this.transport.request<Report>('GET', `/api/v1/reports`, { query });
  }

  getDebtBalances() {
    return this.transport.request<DebtBalances>('GET', `/api/v1/reports/debts`, {});
  }

  getReportSettings() {
    return this.transport.request<ReportSettings>('GET', `/api/v1/reports/settings`, {});
  }

  updateReportSettings(body: ReportSettings) {
    return this.transport.request<ReportSettings>('PUT', `/api/v1/reports/settings`, { body });
  }
}
