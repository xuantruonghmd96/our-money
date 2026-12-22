import type { Category } from '../core/api/client';

export const en = {
  app: 'Our Money', login: 'Sign in', signup: 'Create account', logout: 'Sign out',
  welcome: 'Welcome back', hello: 'Create your account',
  loginIntro: 'Sign in to manage your wallets and spending.',
  signupIntro: 'Start tracking your income and expenses.',
  newHere: 'New to Our Money?', haveAccount: 'Already have an account?',
  email: 'Email address', emailHint: 'you@example.com', password: 'Password',
  passwordHint: 'Enter your password', passwordHelp: 'Use 6 to 128 characters.',
  showPassword: 'Show password', hidePassword: 'Hide password',
  invalidEmail: 'Enter a valid email address.', missingPassword: 'Enter your password.',
  credentials: 'Check your email and password and try again.',
  taken: 'This email is already registered. Try signing in.',
  expired: 'Your session expired. Please sign in again.',
  failed: 'Something went wrong. Please try again.', unavailable: 'Unable to reach the server. Check your connection and try again.',
  invalid: 'Check the information you entered.', missing: 'This item is no longer available.',
  retry: 'Try again', loading: 'Loading…', saving: 'Saving…', save: 'Save', cancel: 'Cancel', close: 'Close',
  back: 'Back', account: 'Account', main: 'Main navigation', search: 'Search transactions',
  noMatches: 'No matching transactions', clear: 'Clear search', more: 'More options',
  wallets: 'Wallets', wallet: 'Wallet', allWallets: 'All wallets', addWallet: 'Add wallet',
  firstWallet: 'Create your first wallet', walletHelp: 'Add a Regular wallet to start recording transactions.',
  walletName: 'Wallet name', walletHint: 'Cash or bank account', currency: 'Currency', regular: 'Regular',
  fixedCurrency: 'You can’t change the currency after creating a wallet.',
  nameRequired: 'Enter a name.', balance: 'Balance', totalBalance: 'Total balance',
  transactions: 'Transactions', addTransaction: 'Add transaction', editTransaction: 'Edit transaction',
  deleteTransaction: 'Delete transaction', confirmDelete: 'Delete this transaction?', delete: 'Delete',
  empty: 'No transactions this month', emptyHelp: 'Add your first income or expense for this month.',
  emptyMonth: 'No transactions for the selected month', emptyFuture: 'No future transactions',
  projectedBalance: 'Projected balance',
  type: 'Transaction type', expense: 'Expense', income: 'Income', note: 'Note', noteHint: 'Write note',
  amount: 'Amount', invalidAmount: 'Enter a positive amount with the correct number of decimal places.',
  category: 'Category', chooseCategory: 'Select category', addCategory: 'Add category',
  categoryName: 'Category name', requiredCategory: 'Choose a category.',
  date: 'Date', dateRequired: 'Select a valid date.', today: 'Today', prevDay: 'Previous day', nextDay: 'Next day',
  excluded: 'Not in reports', exclude: 'Exclude from reports', excludeHelp: 'Count this transaction in the wallet balance only.',
  period: 'Period', lastMonth: 'Last month', thisMonth: 'This month', future: 'Future', jumpToMonth: 'Jump to this month',
  report: 'Report', viewReport: 'View report', inflow: 'Inflow', outflow: 'Outflow',
  net: 'Net', totalsIn: 'Totals in', omitted: 'Excluded currencies', reportCurrency: 'Reporting currency',
  noExpense: 'No expenses in this report', noIncome: 'No income in this report',
  otherPeriod: 'This transaction will appear in the period that includes its date.',
  dayTotal: 'Daily total', changeWallet: 'Choose wallet',
};

const systemNames: Record<string, string> = {
  'income.received_money': 'Received money', 'income.deposit': 'Deposit',
  'income.profit': 'Profit', 'income.other': 'Other',
  'expense.sent_money': 'Sent money', 'expense.withdraw': 'Withdraw',
  'expense.lost': 'Lost', 'expense.other': 'Other',
};

export function categoryName(category: Category): string {
  return category.name ?? systemNames[category.systemKey ?? ''] ?? en.category;
}
