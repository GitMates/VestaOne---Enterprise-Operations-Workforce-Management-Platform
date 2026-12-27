import React, { useState } from 'react';
import { Eye, EyeOff, Lock, ArrowRight, Building2, CheckCircle2, AlertCircle, Key } from 'lucide-react';
import { apiFetch } from '../lib/api';
import type { Employee, RoleDefinition } from '../types/vesta';

interface LoginViewProps {
  onLoginSuccess: (token: string, user: Employee, role: RoleDefinition, remember: boolean) => void;
}

const DEMO_ACCOUNTS = [
  { id: 'VST-001', label: 'Managing Director', name: 'Vikramaditya Sundaram', scope: 'Full Org + MD Private' },
  { id: 'VST-002', label: 'General Manager', name: 'Aravindh Natarajan', scope: 'All 6 Departments' },
  { id: 'VST-006', label: 'Project Dev HOD', name: 'Prakash Rajendran', scope: 'Department Manager' },
  { id: 'VST-003', label: 'HR & Admin HOD', name: 'Meenakshi Ramanathan', scope: 'Department Manager' },
  { id: 'VST-012', label: 'Site Engineer', name: 'Saravanan Muthusamy', scope: 'Employee Workspace' },
];

export const LoginView: React.FC<LoginViewProps> = ({ onLoginSuccess }) => {
  const [identifier, setIdentifier] = useState('');
  const [password, setPassword] = useState('');
  const [orgSecretCode, setOrgSecretCode] = useState('VESTA-2026');
  const [showPassword, setShowPassword] = useState(false);
  const [remember, setRemember] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [forgotOpen, setForgotOpen] = useState(false);
  const [forgotInput, setForgotInput] = useState('');
  const [forgotMsg, setForgotMsg] = useState<string | null>(null);
  const [imgFailed, setImgFailed] = useState(false);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    setLoading(true);
    try {
      const data = await apiFetch<{ token: string; user: Employee; role: RoleDefinition }>(
        '/api/auth/login',
        {
          method: 'POST',
          body: JSON.stringify({ identifier, password, orgSecretCode }),
        },
      );
      onLoginSuccess(data.token, data.user, data.role, remember);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to sign in');
    } finally {
      setLoading(false);
    }
  }

  async function handleDemoSignIn(employeeId: string) {
    setError(null);
    setLoading(true);
    try {
      const data = await apiFetch<{ token: string; user: Employee; role: RoleDefinition }>(
        '/api/auth/demo-login',
        {
          method: 'POST',
          body: JSON.stringify({ employeeId }),
        },
      );
      onLoginSuccess(data.token, data.user, data.role, remember);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to sign in');
    } finally {
      setLoading(false);
    }
  }

  async function handleForgotSubmit(e: React.FormEvent) {
    e.preventDefault();
    setForgotMsg(null);
    try {
      const res = await apiFetch<{ message: string }>('/api/auth/forgot-password', {
        method: 'POST',
        body: JSON.stringify({ identifier: forgotInput }),
      });
      setForgotMsg(res.message);
    } catch (err) {
      setForgotMsg(err instanceof Error ? err.message : 'Failed to send request');
    }
  }

  return (
    <div className="min-h-screen bg-slate-50 grid grid-cols-1 lg:grid-cols-12">
      {/* Architectural Left Visual Panel */}
      <aside className="relative lg:col-span-6 xl:col-span-7 bg-slate-900 text-white flex flex-col justify-between overflow-hidden min-h-[280px] lg:min-h-screen">
        {!imgFailed ? (
          <img
            src="/src/assets/images/vesta_architecture_hero_1795022318144.jpg"
            alt="Vesta architectural development in Coimbatore, Tamil Nadu"
            referrerPolicy="no-referrer"
            onError={() => setImgFailed(true)}
            className="absolute inset-0 w-full h-full object-cover"
          />
        ) : (
          <div className="absolute inset-0 bg-gradient-to-br from-slate-900 via-slate-800 to-blue-950 flex items-center justify-center">
            <Building2 className="w-24 h-24 text-slate-700" />
          </div>
        )}
        <div
          aria-hidden="true"
          className="absolute inset-0 bg-gradient-to-t from-slate-950/90 via-slate-950/50 to-slate-950/35"
        />

        <div className="relative z-10 p-8 lg:p-12 flex items-center justify-between">
          <div>
            <span className="font-display text-2xl font-bold tracking-tight text-white">
              VestaOne
            </span>
            <p className="text-xs text-slate-300 mt-1">
              Vesta Operations · Coimbatore, Tamil Nadu
            </p>
          </div>
        </div>

        <div className="relative z-10 p-8 lg:p-12 max-w-xl">
          <p className="text-xs font-medium tracking-wider text-blue-300 mb-3">
            Enterprise Operations &amp; Workforce Platform
          </p>
          <h1 className="font-display text-3xl lg:text-4xl font-bold leading-tight text-white">
            One Organization. One Platform. Complete Control.
          </h1>
          <p className="mt-4 text-sm lg:text-base text-slate-200 leading-relaxed">
            Unified governance for Vesta&apos;s Managing Director, General Manager, six department
            heads, and site teams across task execution, recurring R&amp;R checklists, attendance,
            and operational reporting.
          </p>
          <div className="mt-6 pt-6 border-t border-white/15 flex flex-wrap gap-x-6 gap-y-2 text-xs text-slate-300">
            <span>Role-Based Access Control</span>
            <span aria-hidden="true">·</span>
            <span>MD-Private Task Isolation</span>
            <span aria-hidden="true">·</span>
            <span>IST (Asia/Kolkata) Audit Trail</span>
          </div>
        </div>
      </aside>

      {/* Right Authentication Form Panel */}
      <main className="lg:col-span-6 xl:col-span-5 flex items-center justify-center p-6 sm:p-10 lg:p-14 bg-white">
        <div className="w-full max-w-md space-y-8">
          <header>
            <h2 className="font-display text-2xl font-bold text-slate-900">
              Sign in to VestaOne
            </h2>
            <p className="mt-1.5 text-sm text-slate-600">
              Enter your corporate credentials to access your role dashboard.
            </p>
          </header>

          {error && (
            <div
              role="alert"
              className="flex items-start gap-2.5 p-3.5 rounded-lg border border-red-200 bg-red-50 text-red-800 text-sm"
            >
              <AlertCircle className="w-4 h-4 mt-0.5 shrink-0 text-red-600" />
              <span>{error}</span>
            </div>
          )}

          {!forgotOpen ? (
            <form onSubmit={handleSubmit} className="space-y-4">
              <div>
                <label htmlFor="vesta-identifier" className="block text-sm font-medium text-slate-700 mb-1.5">
                  Email or Username
                </label>
                <input
                  id="vesta-identifier"
                  type="text"
                  required
                  value={identifier}
                  onChange={(e) => setIdentifier(e.target.value)}
                  placeholder="e.g. md@vesta.in or project.hod"
                  className="w-full px-3.5 py-2.5 text-sm rounded-md border border-slate-300 bg-white text-slate-900 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-blue-600 focus:border-blue-600"
                />
              </div>

              <div>
                <label htmlFor="vesta-password" className="block text-sm font-medium text-slate-700 mb-1.5">
                  Password
                </label>
                <div className="relative">
                  <input
                    id="vesta-password"
                    type={showPassword ? 'text' : 'password'}
                    required
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder="Enter your password"
                    className="w-full px-3.5 py-2.5 pr-10 text-sm rounded-md border border-slate-300 bg-white text-slate-900 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-blue-600 focus:border-blue-600"
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword((v) => !v)}
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                    className="absolute right-2.5 top-1/2 -translate-y-1/2 p-1 text-slate-500 hover:text-slate-800"
                  >
                    {showPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                  </button>
                </div>
              </div>

              <div>
                <div className="flex items-center justify-between mb-1.5">
                  <label htmlFor="vesta-org-code" className="block text-sm font-medium text-slate-700">
                    Organization Secret Code
                  </label>
                  <span className="text-[11px] font-mono text-blue-700 bg-blue-50 px-1.5 py-0.5 rounded">
                    MD Controlled
                  </span>
                </div>
                <div className="relative">
                  <Key className="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
                  <input
                    id="vesta-org-code"
                    type="text"
                    value={orgSecretCode}
                    onChange={(e) => setOrgSecretCode(e.target.value.toUpperCase())}
                    placeholder="e.g. VESTA-2026"
                    className="w-full pl-9 pr-3.5 py-2.5 text-sm font-mono tracking-wider uppercase rounded-md border border-slate-300 bg-white text-slate-900 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-blue-600 focus:border-blue-600"
                  />
                </div>
                <p className="text-[11px] text-slate-500 mt-1">
                  Required for non-MD personnel to log in. Active key is managed exclusively by the MD.
                </p>
              </div>

              <div className="flex items-center justify-between text-sm">
                <label className="inline-flex items-center gap-2 text-slate-700 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={remember}
                    onChange={(e) => setRemember(e.target.checked)}
                    className="w-4 h-4 rounded border-slate-300 text-blue-700 focus:ring-blue-600"
                  />
                  <span>Remember me</span>
                </label>
                <button
                  type="button"
                  onClick={() => {
                    setForgotOpen(true);
                    setForgotMsg(null);
                  }}
                  className="text-blue-700 hover:text-blue-800 font-medium whitespace-nowrap"
                >
                  Forgot password?
                </button>
              </div>

              <button
                type="submit"
                disabled={loading}
                className="w-full py-2.5 px-4 rounded-md bg-blue-700 hover:bg-blue-800 disabled:opacity-60 text-white text-sm font-semibold inline-flex items-center justify-center gap-2 transition-colors whitespace-nowrap"
              >
                <Lock className="w-4 h-4" />
                <span>{loading ? 'Signing in...' : 'Login to VestaOne'}</span>
              </button>
            </form>
          ) : (
            <form onSubmit={handleForgotSubmit} className="space-y-4 p-4 rounded-lg border border-slate-200 bg-slate-50">
              <h3 className="font-display text-sm font-semibold text-slate-900">
                Reset Account Password
              </h3>
              <p className="text-xs text-slate-600">
                Enter your Vesta work email or username. HR &amp; Admin will trigger a reset link.
              </p>
              <input
                type="text"
                required
                value={forgotInput}
                onChange={(e) => setForgotInput(e.target.value)}
                placeholder="email@vesta.in"
                className="w-full px-3 py-2 text-sm rounded-md border border-slate-300 bg-white text-slate-900"
              />
              {forgotMsg && (
                <p className="text-xs text-emerald-700 flex items-center gap-1.5">
                  <CheckCircle2 className="w-3.5 h-3.5 shrink-0" />
                  <span>{forgotMsg}</span>
                </p>
              )}
              <div className="flex items-center gap-2">
                <button
                  type="submit"
                  className="px-4 py-2 rounded-md bg-blue-700 hover:bg-blue-800 text-white text-xs font-semibold whitespace-nowrap"
                >
                  Send Reset Request
                </button>
                <button
                  type="button"
                  onClick={() => setForgotOpen(false)}
                  className="px-4 py-2 rounded-md border border-slate-300 bg-white text-slate-700 text-xs font-medium hover:bg-slate-100 whitespace-nowrap"
                >
                  Back to Login
                </button>
              </div>
            </form>
          )}

          {/* Quick Role Directory for Instant Multi-Role Exploration */}
          <section className="pt-6 border-t border-slate-200">
            <div className="flex items-center justify-between mb-3">
              <h3 className="font-display text-xs font-semibold text-slate-700">
                Quick Role Access (Default Password: vesta123)
              </h3>
            </div>
            <div className="space-y-2">
              {DEMO_ACCOUNTS.map((acc) => (
                <button
                  key={acc.id}
                  type="button"
                  disabled={loading}
                  onClick={() => handleDemoSignIn(acc.id)}
                  className="w-full text-left px-3.5 py-2.5 rounded-md border border-slate-200 hover:border-blue-600 hover:bg-blue-50/40 transition-colors flex items-center justify-between gap-3 group"
                >
                  <div className="min-w-0">
                    <div className="flex items-center gap-2 text-sm font-semibold text-slate-900">
                      <span className="truncate">{acc.name}</span>
                    </div>
                    <div className="text-xs text-slate-500 mt-0.5 flex items-center gap-1.5">
                      <span>{acc.label}</span>
                      <span aria-hidden="true">·</span>
                      <span>{acc.scope}</span>
                    </div>
                  </div>
                  <ArrowRight className="w-4 h-4 text-slate-400 group-hover:text-blue-700 shrink-0 transition-transform group-hover:translate-x-0.5" />
                </button>
              ))}
            </div>
          </section>
        </div>
      </main>
    </div>
  );
};
