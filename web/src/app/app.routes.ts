import { Routes } from '@angular/router';
import { signedIn, signedOut } from './core/auth/session';
import { Account } from './features/account/account';
import { AuthPage } from './features/auth/auth';
import { Categories } from './features/categories/categories';
import { Dashboard } from './features/transactions/dashboard';
import { Wallets } from './features/wallets/wallets';
import { Report } from './features/reports/report';
import { Shell } from './shell';

const loadEditor = () => import('./features/transactions/editor').then(module => module.Editor);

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
      { path: 'transactions/new', loadComponent: loadEditor },
      { path: 'transactions/transfer', loadComponent: loadEditor, data: { action: 'transfer' } },
      { path: 'transactions/adjust-balance', loadComponent: loadEditor, data: { action: 'adjust' } },
      { path: 'transactions/:id', loadComponent: loadEditor },
      { path: 'wallets', component: Wallets, data: { mainTab: true } },
      { path: 'report', component: Report, data: { mainTab: true } },
      { path: 'categories', component: Categories },
      { path: 'events', loadComponent: () => import('./features/events/events').then(m => m.Events) },
      { path: 'participants', loadComponent: () => import('./features/participants/participants').then(m => m.Participants) },
      { path: 'account', component: Account, data: { mainTab: true } },
    ],
  },
  { path: '**', redirectTo: 'transactions' },
];
