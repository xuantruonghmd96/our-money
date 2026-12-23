import { Routes } from '@angular/router';
import { signedIn, signedOut } from './core/auth/session';
import { Account } from './features/account/account';
import { AuthPage } from './features/auth/auth';
import { Categories } from './features/categories/categories';
import { Dashboard } from './features/transactions/dashboard';
import { Editor } from './features/transactions/editor';
import { Wallets } from './features/wallets/wallets';
import { Report } from './features/reports/report';
import { Shell } from './shell';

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
      { path: 'transactions/new', component: Editor },
      { path: 'transactions/:id', component: Editor },
      { path: 'wallets', component: Wallets, data: { mainTab: true } },
      { path: 'report', component: Report, data: { mainTab: true } },
      { path: 'categories', component: Categories },
      { path: 'account', component: Account, data: { mainTab: true } },
    ],
  },
  { path: '**', redirectTo: 'transactions' },
];
