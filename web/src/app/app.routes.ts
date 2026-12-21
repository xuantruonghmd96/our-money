import { Routes } from '@angular/router';
import { signedIn, signedOut } from './core/auth/session';
import { AuthPage } from './features/auth/auth';
import { Dashboard } from './features/transactions/dashboard';
import { Editor } from './features/transactions/editor';
import { Wallets } from './features/wallets/wallets';
import { Report } from './features/reports/report';
import { Shell } from './shell';

export const routes: Routes = [
  { path: 'login', component: AuthPage, canActivate: [signedOut] },
  { path: 'signup', component: AuthPage, canActivate: [signedOut], data: { signup: true } },
  {
    path: '', component: Shell, canActivate: [signedIn],
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'transactions' },
      { path: 'transactions', component: Dashboard },
      { path: 'transactions/new', component: Editor },
      { path: 'transactions/:id', component: Editor },
      { path: 'wallets', component: Wallets },
      { path: 'report', component: Report },
    ],
  },
  { path: '**', redirectTo: 'transactions' },
];
