import { Routes } from '@angular/router';
import { signedIn, signedOut } from './core/auth/session';
import { Account } from './features/account/account';
import { AuthPage } from './features/auth/auth';
import { Dashboard } from './features/transactions/dashboard';
import { Shell } from './shell';

const loadEditor = () => import('./features/transactions/editor').then(module => module.EditorPage);

export const routes: Routes = [
  { path: 'verify-email', component: AuthPage, canActivate: [signedOut] },
  { path: 'reset-password', component: AuthPage },
  { path: 'forgot-password', component: AuthPage },
  { path: 'resend-verification', component: AuthPage },
  { path: 'login', component: AuthPage, canActivate: [signedOut] },
  { path: 'signup', component: AuthPage, canActivate: [signedOut] },
  {
    path: '', component: Shell, canActivate: [signedIn],
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'transactions' },
      { path: 'transactions', component: Dashboard, data: { mainTab: true } },
      { path: 'transactions/new', loadComponent: loadEditor, data: { editor: true } },
      { path: 'transactions/transfer', loadComponent: loadEditor, data: { editor: true, action: 'transfer' } },
      { path: 'transactions/adjust-balance', loadComponent: loadEditor, data: { editor: true, action: 'adjust' } },
      { path: 'transactions/:id', loadComponent: loadEditor, data: { editor: true } },
      { path: 'wallets', loadComponent: () => import('./features/wallets/wallets').then(m => m.Wallets) },
      { path: 'report', loadComponent: () => import('./features/reports/report').then(m => m.Report) },
      { path: 'settings', loadComponent: () => import('./features/account/settings').then(m => m.Settings) },
      { path: 'debt', loadComponent: () => import('./features/debt/debt').then(m => m.Debt), data: { mainTab: true } },
      { path: 'debt/:person', loadComponent: () => import('./features/debt/debt-person').then(m => m.DebtPerson) },
      { path: 'categories', loadComponent: () => import('./features/categories/categories').then(m => m.Categories) },
      { path: 'events', loadComponent: () => import('./features/events/events').then(m => m.Events) },
      { path: 'participants', loadComponent: () => import('./features/participants/participants').then(m => m.Participants) },
      { path: 'account', component: Account, data: { mainTab: true } },
    ],
  },
  { path: '**', redirectTo: 'transactions' },
];
