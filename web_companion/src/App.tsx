import { useEffect, useMemo, useState, type FormEvent } from 'react';
import { onAuthStateChanged, signInWithPopup, signOut, type User } from 'firebase/auth';
import {
  collection,
  doc,
  onSnapshot,
  setDoc,
  Timestamp,
} from 'firebase/firestore';
import { firebaseAuth, firestoreDb, googleProvider, isFirebaseConfigured } from './firebase';
import type {
  AppointmentDoc,
  AppPreferencesDoc,
  ClientDoc,
  TemplateDoc,
  WebThemeMode,
  WebViewTab,
} from './types';
import {
  BUILT_IN_TEMPLATES,
  PAYPAL_SUPPORT_URL,
  buildAppointmentsCsv,
  buildWhatsAppUrl,
  formatDateTime,
  formatShortDate,
  formatTime,
  hasValidPhone,
  normalizeForSearch,
  renderTemplate,
  shouldAutoConfirmTemplate,
  toDateKey,
  triggerCsvDownload,
  workerColorHex,
} from './utils/formatters';

const DEFAULT_PREFS: AppPreferencesDoc = {
  clientLabelPlural: 'Clientes',
  clientLabelSingular: 'Cliente',
  services: [],
  schedule: { defaultSlotDurationMinutes: 30, slotMinutesFromMidnight: [], breaks: [] },
  nonWorkingPeriods: [],
  multiWorkerEnabled: false,
  workers: [],
  updatedAt: new Date(0),
};

const ACCENT_PRESETS = ['#1A73E8', '#0F766E', '#6D28D9', '#BE123C', '#C2410C', '#15803D', '#334155', '#0284C7'];

function toDate(value: unknown, fallback = new Date(0)): Date {
  if (value instanceof Timestamp) return value.toDate();
  if (value instanceof Date) return value;
  if (typeof value === 'number') return new Date(value);
  if (typeof value === 'string') {
    const parsed = new Date(value);
    return Number.isNaN(parsed.getTime()) ? fallback : parsed;
  }
  return fallback;
}

export function App() {
  const browserLang: 'es' | 'en' =
    typeof navigator !== 'undefined' && navigator.language.toLowerCase().startsWith('es')
      ? 'es'
      : 'en';
  const [lang, setLang] = useState<'es' | 'en'>(browserLang);
  const [themeMode, setThemeMode] = useState<WebThemeMode>('system');
  const [amoled, setAmoled] = useState(false);
  const [accent, setAccent] = useState('#1A73E8');

  const [user, setUser] = useState<User | null>(null);
  const [authReady, setAuthReady] = useState(!isFirebaseConfigured);
  const [authError, setAuthError] = useState<string | null>(null);

  const [tab, setTab] = useState<WebViewTab>('agenda');
  const [selectedDate, setSelectedDate] = useState(() => toDateKey(new Date()));
  const [workerFilter, setWorkerFilter] = useState<string | null>(null);
  const [archiveMode, setArchiveMode] = useState<'past' | 'booked'>('past');
  const [searchQuery, setSearchQuery] = useState('');

  const [appointments, setAppointments] = useState<AppointmentDoc[]>([]);
  const [clients, setClients] = useState<ClientDoc[]>([]);
  const [templates, setTemplates] = useState<TemplateDoc[]>(BUILT_IN_TEMPLATES);
  const [prefs, setPrefs] = useState<AppPreferencesDoc>(DEFAULT_PREFS);

  const [toast, setToast] = useState<string | null>(null);
  const [showApptModal, setShowApptModal] = useState(false);
  const [editingAppt, setEditingAppt] = useState<AppointmentDoc | null>(null);
  const [sendTarget, setSendTarget] = useState<AppointmentDoc | null>(null);
  const [deleteTarget, setDeleteTarget] = useState<AppointmentDoc | null>(null);
  const [editingTemplate, setEditingTemplate] = useState<TemplateDoc | null>(null);

  const isEn = lang === 'en';
  const showToast = (msg: string) => {
    setToast(msg);
    window.setTimeout(() => setToast((cur) => (cur === msg ? null : cur)), 2800);
  };

  useEffect(() => {
    const prefersDark = window.matchMedia?.('(prefers-color-scheme: dark)').matches;
    const effective = themeMode === 'system' ? (prefersDark ? 'dark' : 'light') : themeMode;
    document.documentElement.setAttribute('data-theme', effective);
    document.documentElement.setAttribute('data-amoled', amoled ? 'true' : 'false');
    document.documentElement.style.setProperty('--primary', accent);
  }, [themeMode, amoled, accent]);

  useEffect(() => {
    if (!firebaseAuth) return;
    return onAuthStateChanged(firebaseAuth, (nextUser) => {
      setUser(nextUser);
      setAuthReady(true);
      if (!nextUser) {
        setAppointments([]);
        setClients([]);
        setTemplates(BUILT_IN_TEMPLATES);
        setPrefs(DEFAULT_PREFS);
      }
    });
  }, []);

  useEffect(() => {
    if (!firestoreDb || !user) return;
    const uid = user.uid;

    const unsubAppts = onSnapshot(collection(firestoreDb, 'users', uid, 'appointments'), (snap) => {
      const next: AppointmentDoc[] = [];
      snap.forEach((d) => {
        const data = d.data();
        if (data.deleted === true) return;
        next.push({
          syncId: (data.syncId as string) || d.id,
          googleCalendarEventId: (data.googleCalendarEventId as string) ?? null,
          workerId: (data.workerId as string) ?? null,
          clientSyncId: (data.clientSyncId as string) ?? null,
          clientName: (data.clientName as string) ?? '',
          clientRawPhone: (data.clientRawPhone as string) ?? '',
          clientPhoneE164: (data.clientPhoneE164 as string) ?? '',
          clientGoogleContactId: (data.clientGoogleContactId as string) ?? null,
          title: (data.title as string) ?? '',
          notes: (data.notes as string) ?? null,
          startTime: toDate(data.startTime),
          endTime: toDate(data.endTime),
          reminderSent: Boolean(data.reminderSent),
          deleted: false,
          createdAt: data.createdAt ? toDate(data.createdAt) : null,
          lastModified: toDate(data.lastModified),
        });
      });
      next.sort((a, b) => a.startTime.getTime() - b.startTime.getTime());
      setAppointments(next);
    });

    const unsubClients = onSnapshot(collection(firestoreDb, 'users', uid, 'clients'), (snap) => {
      const next: ClientDoc[] = [];
      snap.forEach((d) => {
        const data = d.data();
        if (data.deleted === true) return;
        next.push({
          syncId: (data.syncId as string) || d.id,
          googleContactId: (data.googleContactId as string) ?? null,
          name: (data.name as string) ?? '',
          rawPhone: (data.rawPhone as string) ?? '',
          phoneE164: (data.phoneE164 as string) ?? '',
          generalNotes: (data.generalNotes as string) ?? null,
          deleted: false,
          lastModified: toDate(data.lastModified),
        });
      });
      next.sort((a, b) => a.name.localeCompare(b.name));
      setClients(next);
    });

    const unsubTemplates = onSnapshot(collection(firestoreDb, 'users', uid, 'templates'), (snap) => {
      const byId = new Map<string, TemplateDoc>(BUILT_IN_TEMPLATES.map((t) => [t.id, t]));
      snap.forEach((d) => {
        const data = d.data();
        const id = (data.id as string) || d.id;
        if (data.deleted === true) {
          byId.delete(id);
          return;
        }
        byId.set(id, {
          id,
          name: (data.name as string) || id,
          body: (data.body as string) || '',
          isDefault: Boolean(data.isDefault),
          deleted: false,
          sortOrder: typeof data.sortOrder === 'number' ? data.sortOrder : 99,
          updatedAt: toDate(data.updatedAt),
        });
      });
      const list = Array.from(byId.values()).sort((a, b) => {
        if (a.isDefault !== b.isDefault) return a.isDefault ? -1 : 1;
        return a.sortOrder - b.sortOrder || a.name.localeCompare(b.name);
      });
      setTemplates(list);
    });

    const unsubPrefs = onSnapshot(doc(firestoreDb, 'users', uid, 'settings', 'preferences'), (snap) => {
      const data = snap.data();
      if (!data) return;
      setPrefs({
        clientLabelPlural: (data.clientLabelPlural as string) || 'Clientes',
        clientLabelSingular: (data.clientLabelSingular as string) || 'Cliente',
        services: Array.isArray(data.services) ? data.services : [],
        schedule: {
          defaultSlotDurationMinutes: data.schedule?.defaultSlotDurationMinutes ?? 30,
          slotMinutesFromMidnight: Array.isArray(data.schedule?.slotMinutesFromMidnight)
            ? data.schedule.slotMinutesFromMidnight
            : [],
          breaks: Array.isArray(data.schedule?.breaks) ? data.schedule.breaks : [],
        },
        nonWorkingPeriods: Array.isArray(data.nonWorkingPeriods) ? data.nonWorkingPeriods : [],
        multiWorkerEnabled: Boolean(data.multiWorkerEnabled),
        workers: Array.isArray(data.workers) ? data.workers : [],
        updatedAt: toDate(data.updatedAt),
      });
    });

    return () => {
      unsubAppts();
      unsubClients();
      unsubTemplates();
      unsubPrefs();
    };
  }, [user]);

  const handleSignIn = async () => {
    if (!firebaseAuth) return;
    setAuthError(null);
    try {
      await signInWithPopup(firebaseAuth, googleProvider);
    } catch {
      setAuthError(isEn ? 'Could not complete Google sign-in.' : 'No se pudo iniciar sesión con Google.');
    }
  };

  const handleSignOut = async () => {
    if (!firebaseAuth) return;
    await signOut(firebaseAuth);
    setAppointments([]);
    setClients([]);
    setTemplates(BUILT_IN_TEMPLATES);
    window.location.reload();
  };

  const workerMap = useMemo(
    () => new Map(prefs.workers.map((w) => [w.id, w])),
    [prefs.workers]
  );

  const dayAppointments = useMemo(() => {
    return appointments.filter((a) => {
      if (toDateKey(a.startTime) !== selectedDate) return false;
      if (workerFilter && a.workerId !== workerFilter) return false;
      return true;
    });
  }, [appointments, selectedDate, workerFilter]);

  const activeNonWorking = useMemo(
    () =>
      prefs.nonWorkingPeriods.find(
        (p) => selectedDate >= p.startDate && selectedDate <= p.endDate
      ),
    [prefs.nonWorkingPeriods, selectedDate]
  );

  const archiveItems = useMemo(() => {
    const nowMs = Date.now();
    const q = normalizeForSearch(searchQuery);
    const list = appointments.filter((a) => {
      if (workerFilter && a.workerId !== workerFilter) return false;
      if (archiveMode === 'past' && a.endTime.getTime() >= nowMs) return false;
      if (!q) return true;
      return (
        normalizeForSearch(a.clientName).includes(q) ||
        normalizeForSearch(a.title).includes(q) ||
        normalizeForSearch(a.notes ?? '').includes(q)
      );
    });
    if (archiveMode === 'booked') {
      list.sort(
        (a, b) =>
          (b.createdAt ?? b.lastModified).getTime() - (a.createdAt ?? a.lastModified).getTime()
      );
    } else {
      list.sort((a, b) => b.startTime.getTime() - a.startTime.getTime());
    }
    return list;
  }, [appointments, archiveMode, searchQuery, workerFilter]);

  const filteredClients = useMemo(() => {
    const q = normalizeForSearch(searchQuery);
    if (!q) return clients;
    return clients.filter(
      (c) =>
        normalizeForSearch(c.name).includes(q) ||
        normalizeForSearch(c.phoneE164).includes(q) ||
        normalizeForSearch(c.generalNotes ?? '').includes(q)
    );
  }, [clients, searchQuery]);

  const toggleConfirmed = async (appt: AppointmentDoc) => {
    if (!firestoreDb || !user) return;
    await setDoc(
      doc(firestoreDb, 'users', user.uid, 'appointments', appt.syncId),
      {
        reminderSent: !appt.reminderSent,
        lastModified: Timestamp.fromDate(new Date()),
      },
      { merge: true }
    );
    showToast(isEn ? 'Status updated' : 'Estado actualizado');
  };

  const confirmDeleteAppt = async (appt: AppointmentDoc) => {
    if (!firestoreDb || !user) return;
    await setDoc(
      doc(firestoreDb, 'users', user.uid, 'appointments', appt.syncId),
      {
        syncId: appt.syncId,
        deleted: true,
        lastModified: Timestamp.fromDate(new Date()),
      },
      { merge: true }
    );
    setDeleteTarget(null);
    showToast(isEn ? 'Appointment deleted' : 'Cita eliminada');
  };

  const handleSaveAppointment = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!firestoreDb || !user) return;
    const fd = new FormData(e.currentTarget);
    const title = String(fd.get('title') ?? '').trim();
    const clientName = String(fd.get('clientName') ?? '').trim();
    const phone = String(fd.get('phone') ?? '').trim();
    const dateStr = String(fd.get('date') ?? selectedDate);
    const startStr = String(fd.get('start') ?? '10:00');
    const durationMin = Math.max(10, Number(fd.get('duration') ?? 60));
    const notes = String(fd.get('notes') ?? '').trim();
    const workerId = String(fd.get('workerId') ?? '').trim() || null;

    if (!title || !clientName) return;

    const startTime = new Date(`${dateStr}T${startStr}:00`);
    const endTime = new Date(startTime.getTime() + durationMin * 60000);
    const now = new Date();
    const syncId = editingAppt?.syncId ?? `web-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
    const e164 = phone.replace(/[^0-9]/g, '');

    await setDoc(
      doc(firestoreDb, 'users', user.uid, 'appointments', syncId),
      {
        syncId,
        workerId: prefs.multiWorkerEnabled ? workerId : null,
        clientName,
        clientRawPhone: phone,
        clientPhoneE164: e164,
        title,
        notes: notes || null,
        startTime: Timestamp.fromDate(startTime),
        endTime: Timestamp.fromDate(endTime),
        reminderSent: editingAppt ? editingAppt.reminderSent : endTime.getTime() < now.getTime(),
        deleted: false,
        createdAt: Timestamp.fromDate(editingAppt?.createdAt ?? now),
        lastModified: Timestamp.fromDate(now),
      },
      { merge: true }
    );
    setShowApptModal(false);
    setEditingAppt(null);
    showToast(isEn ? 'Appointment saved' : 'Cita guardada');
  };

  const handleSaveTemplate = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!firestoreDb || !user || !editingTemplate) return;
    const fd = new FormData(e.currentTarget);
    const name = String(fd.get('name') ?? '').trim();
    const body = String(fd.get('body') ?? '').trim();
    const isDefault = Boolean(fd.get('isDefault'));
    if (!name || !body) return;
    const now = new Date();

    if (isDefault) {
      for (const tpl of templates) {
        if (tpl.isDefault && tpl.id !== editingTemplate.id) {
          await setDoc(
            doc(firestoreDb, 'users', user.uid, 'templates', tpl.id),
            { id: tpl.id, isDefault: false, updatedAt: Timestamp.fromDate(now) },
            { merge: true }
          );
        }
      }
    }

    await setDoc(
      doc(firestoreDb, 'users', user.uid, 'templates', editingTemplate.id),
      {
        id: editingTemplate.id,
        name,
        body,
        isDefault,
        deleted: false,
        sortOrder: editingTemplate.sortOrder,
        updatedAt: Timestamp.fromDate(now),
      },
      { merge: true }
    );
    setEditingTemplate(null);
    showToast(isEn ? 'Template saved' : 'Plantilla guardada');
  };

  if (!isFirebaseConfigured) {
    return (
      <div className="auth-screen">
        <div className="card auth-card stack">
          <div className="brand" style={{ justifyContent: 'center', paddingBottom: 0 }}>
            <div className="brand-mark">N</div>
            <span className="brand-name">NUDGE</span>
          </div>
          <h1 className="page-title">{isEn ? 'Web Companion Setup' : 'Configuración Companion Web'}</h1>
          <p className="muted">
            {isEn
              ? 'Copy web_companion/.env.example to .env and add your Firebase Web App credentials to connect to the same Firestore workspace.'
              : 'Copia web_companion/.env.example a .env y agrega las credenciales Web de tu proyecto Firebase para sincronizar con Nudge.'}
          </p>
        </div>
      </div>
    );
  }

  if (!authReady) {
    return (
      <div className="auth-screen">
        <p className="muted">{isEn ? 'Loading...' : 'Cargando...'}</p>
      </div>
    );
  }

  if (!user) {
    return (
      <div className="auth-screen">
        <div className="card auth-card stack">
          <div className="brand" style={{ justifyContent: 'center', paddingBottom: 0 }}>
            <div className="brand-mark">N</div>
            <span className="brand-name">NUDGE</span>
          </div>
          <h1 className="page-title">Companion Web</h1>
          <p className="muted">
            {isEn
              ? 'Sign in with the same Google account used in Nudge Android to view and manage your live schedule, archive, clients, templates, and exports.'
              : 'Inicia sesión con la misma cuenta de Google que usas en Nudge Android para gestionar tu agenda, archivo, clientes, plantillas y reportes.'}
          </p>
          <button type="button" className="btn btn-primary" onClick={handleSignIn}>
            {isEn ? 'Sign in with Google' : 'Iniciar sesión con Google'}
          </button>
          {authError && <p style={{ color: 'var(--danger)', margin: 0 }}>{authError}</p>}
        </div>
      </div>
    );
  }

  return (
    <div className="app-shell">
      <aside className="sidebar no-print">
        <div className="brand">
          <div className="brand-mark">N</div>
          <span className="brand-name">NUDGE</span>
        </div>

        {(
          [
            ['agenda', isEn ? 'Schedule' : 'Agenda'],
            ['archive', isEn ? 'Archive' : 'Archivo'],
            ['clients', prefs.clientLabelPlural],
            ['templates', isEn ? 'Templates' : 'Plantillas'],
            ['settings', isEn ? 'Settings' : 'Ajustes'],
          ] as Array<[WebViewTab, string]>
        ).map(([id, label]) => (
          <button
            key={id}
            type="button"
            className={`nav-btn ${tab === id ? 'active' : ''}`}
            onClick={() => {
              setTab(id);
              setSearchQuery('');
            }}
          >
            {label}
          </button>
        ))}

        <div className="sidebar-footer">
          <div className="user-pill">{user.displayName || user.email}</div>
          <button type="button" className="btn" onClick={handleSignOut}>
            {isEn ? 'Sign out' : 'Cerrar sesión'}
          </button>
        </div>
      </aside>

      <main className="main">
        {tab === 'agenda' && (
          <div className="stack">
            <div className="page-header no-print">
              <div>
                <h1 className="page-title">{isEn ? 'Schedule' : 'Agenda'}</h1>
                <p className="page-subtitle">
                  {dayAppointments.length}{' '}
                  {isEn ? 'appointments' : 'citas'} · {selectedDate}
                </p>
              </div>
              <div className="row">
                <input
                  type="date"
                  className="input"
                  style={{ width: 'auto' }}
                  value={selectedDate}
                  onChange={(e) => setSelectedDate(e.target.value)}
                />
                <button
                  type="button"
                  className="btn"
                  onClick={() => setSelectedDate(toDateKey(new Date()))}
                >
                  {isEn ? 'Today' : 'Hoy'}
                </button>
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={() => {
                    setEditingAppt(null);
                    setShowApptModal(true);
                  }}
                >
                  + {isEn ? 'New appointment' : 'Nueva cita'}
                </button>
              </div>
            </div>

            {prefs.multiWorkerEnabled && prefs.workers.length > 0 && (
              <div className="row no-print">
                <button
                  type="button"
                  className={`chip ${workerFilter === null ? 'selected' : ''}`}
                  onClick={() => setWorkerFilter(null)}
                >
                  {isEn ? 'All' : 'Todos'}
                </button>
                {prefs.workers.map((w) => (
                  <button
                    key={w.id}
                    type="button"
                    className={`chip ${workerFilter === w.id ? 'selected' : ''}`}
                    onClick={() => setWorkerFilter(workerFilter === w.id ? null : w.id)}
                  >
                    <span className="dot" style={{ background: workerColorHex(w.colorId) }} />
                    {w.name}
                  </button>
                ))}
              </div>
            )}

            {activeNonWorking && (
              <div className="card" style={{ borderColor: 'var(--primary)' }}>
                <strong>{activeNonWorking.label}</strong>
                <div className="muted">
                  {activeNonWorking.startDate} → {activeNonWorking.endDate}
                </div>
              </div>
            )}

            {dayAppointments.length === 0 ? (
              <div className="card empty-state">
                {selectedDate < toDateKey(new Date())
                  ? isEn
                    ? 'You had no appointments on this day.'
                    : 'No tuviste citas en este día.'
                  : isEn
                    ? 'No appointments scheduled for this day.'
                    : 'No hay citas agendadas para este día.'}
              </div>
            ) : (
              dayAppointments.map((appt) => {
                const worker = appt.workerId ? workerMap.get(appt.workerId) : undefined;
                return (
                  <div
                    key={appt.syncId}
                    className="card appt-card"
                    style={{
                      borderLeftColor: worker ? workerColorHex(worker.colorId) : 'var(--primary)',
                    }}
                  >
                    <div className="grow">
                      <div className="row">
                        <span className="badge badge-primary">
                          {formatTime(appt.startTime, lang)} – {formatTime(appt.endTime, lang)}
                        </span>
                        {appt.reminderSent && (
                          <span className="badge badge-success">
                            {isEn ? 'Confirmed' : 'Confirmada'}
                          </span>
                        )}
                        {worker && (
                          <span className="badge">
                            <span
                              className="dot"
                              style={{ background: workerColorHex(worker.colorId) }}
                            />
                            {worker.name}
                          </span>
                        )}
                      </div>
                      <h3 className="appt-title">{appt.title}</h3>
                      <div className="muted">
                        {appt.clientName}
                        {appt.clientPhoneE164 ? ` · +${appt.clientPhoneE164}` : ` · ${isEn ? 'No phone' : 'Sin teléfono'}`}
                      </div>
                      {appt.notes && <p className="muted" style={{ margin: '6px 0 0' }}>{appt.notes}</p>}
                    </div>
                    <div className="row no-print">
                      {hasValidPhone(appt.clientPhoneE164) && (
                        <button
                          type="button"
                          className="btn btn-tonal"
                          onClick={() => setSendTarget(appt)}
                        >
                          WhatsApp
                        </button>
                      )}
                      <button
                        type="button"
                        className="btn"
                        onClick={() => void toggleConfirmed(appt)}
                      >
                        {appt.reminderSent
                          ? isEn
                            ? 'Unconfirm'
                            : 'Desconfirmar'
                          : isEn
                            ? 'Confirm'
                            : 'Confirmar'}
                      </button>
                      <button
                        type="button"
                        className="btn"
                        onClick={() => {
                          setEditingAppt(appt);
                          setShowApptModal(true);
                        }}
                      >
                        {isEn ? 'Edit' : 'Editar'}
                      </button>
                      <button
                        type="button"
                        className="btn btn-danger"
                        onClick={() => setDeleteTarget(appt)}
                      >
                        {isEn ? 'Delete' : 'Eliminar'}
                      </button>
                    </div>
                  </div>
                );
              })
            )}
          </div>
        )}

        {tab === 'archive' && (
          <div className="stack">
            <div className="page-header">
              <div>
                <h1 className="page-title">{isEn ? 'Archive' : 'Archivo'}</h1>
                <p className="page-subtitle">
                  {archiveItems.length} {isEn ? 'records' : 'registros'}
                </p>
              </div>
              <div className="row no-print">
                <button
                  type="button"
                  className="btn btn-tonal"
                  onClick={() => {
                    const csv = buildAppointmentsCsv(archiveItems, prefs, lang, new Date());
                    triggerCsvDownload(`nudge-archive-${toDateKey(new Date())}.csv`, csv);
                    showToast(isEn ? 'CSV downloaded' : 'CSV descargado');
                  }}
                >
                  {isEn ? 'Export CSV' : 'Exportar CSV'}
                </button>
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={() => window.print()}
                >
                  {isEn ? 'Print / PDF' : 'Imprimir / PDF'}
                </button>
              </div>
            </div>

            <div className="row no-print">
              <button
                type="button"
                className={`chip ${archiveMode === 'past' ? 'selected' : ''}`}
                onClick={() => setArchiveMode('past')}
              >
                {isEn ? 'Past' : 'Pasadas'}
              </button>
              <button
                type="button"
                className={`chip ${archiveMode === 'booked' ? 'selected' : ''}`}
                onClick={() => setArchiveMode('booked')}
              >
                {isEn ? 'Booking archive' : 'Archivo de citas'}
              </button>
              <input
                type="search"
                className="input grow"
                placeholder={isEn ? 'Search client, service or note...' : 'Buscar cliente, servicio o nota...'}
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
              />
            </div>

            <div className="card table-wrap">
              <table>
                <thead>
                  <tr>
                    <th>{isEn ? 'Booked' : 'Agendada'}</th>
                    <th>{isEn ? 'For' : 'Para'}</th>
                    <th>{isEn ? 'Service' : 'Servicio'}</th>
                    <th>{prefs.clientLabelSingular}</th>
                    <th>{isEn ? 'Status' : 'Estado'}</th>
                  </tr>
                </thead>
                <tbody>
                  {archiveItems.map((appt) => (
                    <tr key={appt.syncId}>
                      <td>{formatDateTime(appt.createdAt ?? appt.lastModified, lang)}</td>
                      <td>
                        {formatShortDate(appt.startTime, lang)} · {formatTime(appt.startTime, lang)}
                      </td>
                      <td>
                        <strong>{appt.title}</strong>
                      </td>
                      <td>{appt.clientName}</td>
                      <td>
                        <span className={`badge ${appt.reminderSent ? 'badge-success' : ''}`}>
                          {appt.reminderSent
                            ? isEn
                              ? 'Confirmed'
                              : 'Confirmada'
                            : isEn
                              ? 'Pending'
                              : 'Pendiente'}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {archiveItems.length === 0 && (
                <div className="empty-state">
                  {isEn ? 'No records match your filters.' : 'No hay registros con esos filtros.'}
                </div>
              )}
            </div>
          </div>
        )}

        {tab === 'clients' && (
          <div className="stack">
            <div className="page-header">
              <div>
                <h1 className="page-title">{prefs.clientLabelPlural}</h1>
                <p className="page-subtitle">
                  {filteredClients.length} {prefs.clientLabelPlural.toLowerCase()}
                </p>
              </div>
              <input
                type="search"
                className="input grow"
                style={{ maxWidth: 320 }}
                placeholder={isEn ? 'Search...' : 'Buscar...'}
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
              />
            </div>

            {filteredClients.length === 0 ? (
              <div className="card empty-state">
                {isEn ? 'No clients synced yet.' : 'No hay registros sincronizados.'}
              </div>
            ) : (
              filteredClients.map((client) => {
                const history = appointments.filter(
                  (a) =>
                    (a.clientSyncId && a.clientSyncId === client.syncId) ||
                    a.clientName === client.name
                );
                return (
                  <div key={client.syncId} className="card">
                    <div className="row" style={{ justifyContent: 'space-between' }}>
                      <div>
                        <h3 className="appt-title" style={{ marginTop: 0 }}>{client.name}</h3>
                        <div className="muted">
                          {client.phoneE164 ? `+${client.phoneE164}` : isEn ? 'No phone' : 'Sin teléfono'} ·{' '}
                          {history.length} {isEn ? 'appointments' : 'citas'}
                        </div>
                      </div>
                      <button
                        type="button"
                        className="btn btn-tonal no-print"
                        onClick={() => {
                          const csv = buildAppointmentsCsv(history, prefs, lang, new Date());
                          triggerCsvDownload(`nudge-${client.name.toLowerCase().replace(/\s+/g, '-')}.csv`, csv);
                          showToast(isEn ? 'History exported' : 'Historial exportado');
                        }}
                      >
                        CSV
                      </button>
                    </div>
                    {client.generalNotes && (
                      <p className="muted" style={{ margin: '8px 0 0' }}>{client.generalNotes}</p>
                    )}
                  </div>
                );
              })
            )}
          </div>
        )}

        {tab === 'templates' && (
          <div className="stack">
            <div className="page-header">
              <div>
                <h1 className="page-title">{isEn ? 'WhatsApp Templates' : 'Plantillas de WhatsApp'}</h1>
                <p className="page-subtitle">
                  {'{cliente} · {fecha} · {hora} · {servicio} · {agente} · {duracion}'}
                </p>
              </div>
              <button
                type="button"
                className="btn btn-primary"
                onClick={() =>
                  setEditingTemplate({
                    id: `tpl_${Date.now()}`,
                    name: '',
                    body: 'Hola {cliente}, ',
                    isDefault: false,
                    deleted: false,
                    sortOrder: templates.length + 1,
                    updatedAt: new Date(),
                  })
                }
              >
                + {isEn ? 'New template' : 'Nueva plantilla'}
              </button>
            </div>

            {templates.map((tpl) => (
              <div key={tpl.id} className="card">
                <div className="row" style={{ justifyContent: 'space-between' }}>
                  <div className="row">
                    <strong>{tpl.name}</strong>
                    {tpl.isDefault && (
                      <span className="badge badge-primary">
                        {isEn ? 'Default' : 'Predeterminada'}
                      </span>
                    )}
                  </div>
                  <button
                    type="button"
                    className="btn"
                    onClick={() => setEditingTemplate(tpl)}
                  >
                    {isEn ? 'Edit' : 'Editar'}
                  </button>
                </div>
                <p className="muted" style={{ marginBottom: 0 }}>{tpl.body}</p>
              </div>
            ))}
          </div>
        )}

        {tab === 'settings' && (
          <div className="stack">
            <h1 className="page-title">{isEn ? 'Settings' : 'Ajustes'}</h1>

            <div className="card stack">
              <strong>{isEn ? 'Appearance' : 'Personalización'}</strong>
              <div className="row">
                {(['system', 'light', 'dark'] as WebThemeMode[]).map((mode) => (
                  <button
                    key={mode}
                    type="button"
                    className={`chip ${themeMode === mode ? 'selected' : ''}`}
                    onClick={() => setThemeMode(mode)}
                  >
                    {mode}
                  </button>
                ))}
                <button
                  type="button"
                  className={`chip ${amoled ? 'selected' : ''}`}
                  onClick={() => setAmoled(!amoled)}
                >
                  AMOLED #000000
                </button>
                <button
                  type="button"
                  className="chip"
                  onClick={() => setLang(lang === 'es' ? 'en' : 'es')}
                >
                  {lang.toUpperCase()}
                </button>
              </div>
              <div className="palette-grid">
                {ACCENT_PRESETS.map((hex) => (
                  <button
                    key={hex}
                    type="button"
                    aria-label={hex}
                    className={`swatch ${accent === hex ? 'active' : ''}`}
                    style={{ background: hex }}
                    onClick={() => setAccent(hex)}
                  />
                ))}
              </div>
            </div>

            <div className="card stack">
              <strong>{isEn ? 'Support Nudge' : 'Apoyar a Nudge'}</strong>
              <p className="muted" style={{ margin: 0 }}>
                {isEn
                  ? 'Nudge stays free with no ads. Support development optionally via PayPal.'
                  : 'Nudge es gratis y sin anuncios. Puedes apoyar el proyecto opcionalmente por PayPal.'}
              </p>
              <div>
                <a
                  href={PAYPAL_SUPPORT_URL}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="btn btn-primary"
                  style={{ textDecoration: 'none' }}
                >
                  {isEn ? 'Support via PayPal' : 'Apoyar con PayPal'}
                </a>
              </div>
            </div>
          </div>
        )}
      </main>

      {showApptModal && (
        <div className="modal-backdrop" onClick={() => setShowApptModal(false)}>
          <div className="modal" onClick={(e) => e.stopPropagation()}>
            <h2 style={{ marginTop: 0 }}>
              {editingAppt
                ? isEn
                  ? 'Edit appointment'
                  : 'Editar cita'
                : isEn
                  ? 'New appointment'
                  : 'Nueva cita'}
            </h2>
            <form className="stack" onSubmit={handleSaveAppointment}>
              <div>
                <label className="label">{isEn ? 'Service / Title' : 'Servicio / Título'}</label>
                <input
                  name="title"
                  required
                  className="input"
                  defaultValue={editingAppt?.title ?? ''}
                />
              </div>
              <div>
                <label className="label">{prefs.clientLabelSingular}</label>
                <input
                  name="clientName"
                  required
                  className="input"
                  defaultValue={editingAppt?.clientName ?? ''}
                />
              </div>
              <div>
                <label className="label">{isEn ? 'WhatsApp phone (optional)' : 'Teléfono WhatsApp (opcional)'}</label>
                <input
                  name="phone"
                  className="input"
                  defaultValue={editingAppt?.clientRawPhone ?? editingAppt?.clientPhoneE164 ?? ''}
                />
              </div>
              <div className="row">
                <div className="grow">
                  <label className="label">{isEn ? 'Date' : 'Fecha'}</label>
                  <input
                    name="date"
                    type="date"
                    className="input"
                    defaultValue={editingAppt ? toDateKey(editingAppt.startTime) : selectedDate}
                  />
                </div>
                <div className="grow">
                  <label className="label">{isEn ? 'Start' : 'Inicio'}</label>
                  <input
                    name="start"
                    type="time"
                    className="input"
                    defaultValue={
                      editingAppt ? formatTime(editingAppt.startTime, 'en').slice(0, 5) : '10:00'
                    }
                  />
                </div>
                <div className="grow">
                  <label className="label">{isEn ? 'Minutes' : 'Minutos'}</label>
                  <input
                    name="duration"
                    type="number"
                    min={10}
                    max={480}
                    className="input"
                    defaultValue={
                      editingAppt
                        ? Math.round(
                            (editingAppt.endTime.getTime() - editingAppt.startTime.getTime()) /
                              60000
                          )
                        : 60
                    }
                  />
                </div>
              </div>
              {prefs.multiWorkerEnabled && prefs.workers.length > 0 && (
                <div>
                  <label className="label">{isEn ? 'Worker' : 'Agente'}</label>
                  <select
                    name="workerId"
                    className="select"
                    defaultValue={editingAppt?.workerId ?? prefs.workers[0]?.id ?? ''}
                  >
                    {prefs.workers.map((w) => (
                      <option key={w.id} value={w.id}>
                        {w.name}
                      </option>
                    ))}
                  </select>
                </div>
              )}
              <div>
                <label className="label">{isEn ? 'Notes' : 'Notas'}</label>
                <textarea name="notes" className="textarea" defaultValue={editingAppt?.notes ?? ''} />
              </div>
              <div className="row" style={{ justifyContent: 'flex-end' }}>
                <button type="button" className="btn" onClick={() => setShowApptModal(false)}>
                  {isEn ? 'Cancel' : 'Cancelar'}
                </button>
                <button type="submit" className="btn btn-primary">
                  {isEn ? 'Save' : 'Guardar'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {sendTarget && (
        <SendModal
          appointment={sendTarget}
          templates={templates}
          workerName={sendTarget.workerId ? workerMap.get(sendTarget.workerId)?.name ?? '' : ''}
          lang={lang}
          onClose={() => setSendTarget(null)}
          onMarkConfirmed={async () => {
            if (!sendTarget.reminderSent) {
              await toggleConfirmed(sendTarget);
            }
          }}
        />
      )}

      {deleteTarget && (
        <div className="modal-backdrop" onClick={() => setDeleteTarget(null)}>
          <div className="modal stack" onClick={(e) => e.stopPropagation()}>
            <h2 style={{ margin: 0 }}>{isEn ? 'Delete appointment' : 'Eliminar cita'}</h2>
            <p className="muted" style={{ margin: 0 }}>
              {deleteTarget.title} — {deleteTarget.clientName}
            </p>
            <div className="row" style={{ justifyContent: 'flex-end' }}>
              <button type="button" className="btn" onClick={() => setDeleteTarget(null)}>
                {isEn ? 'Cancel' : 'Cancelar'}
              </button>
              <button
                type="button"
                className="btn btn-danger"
                onClick={() => void confirmDeleteAppt(deleteTarget)}
              >
                {isEn ? 'Delete' : 'Eliminar'}
              </button>
            </div>
          </div>
        </div>
      )}

      {editingTemplate && (
        <div className="modal-backdrop" onClick={() => setEditingTemplate(null)}>
          <div className="modal" onClick={(e) => e.stopPropagation()}>
            <h2 style={{ marginTop: 0 }}>{isEn ? 'Edit template' : 'Editar plantilla'}</h2>
            <form className="stack" onSubmit={handleSaveTemplate}>
              <div>
                <label className="label">{isEn ? 'Name' : 'Nombre'}</label>
                <input
                  name="name"
                  required
                  className="input"
                  defaultValue={editingTemplate.name}
                />
              </div>
              <div>
                <label className="label">{isEn ? 'Message' : 'Mensaje'}</label>
                <textarea
                  name="body"
                  required
                  className="textarea"
                  defaultValue={editingTemplate.body}
                />
              </div>
              <label className="row" style={{ cursor: 'pointer' }}>
                <input
                  type="checkbox"
                  name="isDefault"
                  defaultChecked={editingTemplate.isDefault}
                />
                <span>{isEn ? 'Set as default template' : 'Usar como predeterminada'}</span>
              </label>
              <div className="row" style={{ justifyContent: 'flex-end' }}>
                <button type="button" className="btn" onClick={() => setEditingTemplate(null)}>
                  {isEn ? 'Cancel' : 'Cancelar'}
                </button>
                <button type="submit" className="btn btn-primary">
                  {isEn ? 'Save' : 'Guardar'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {toast && <div className="toast">{toast}</div>}
    </div>
  );
}

function SendModal(props: {
  appointment: AppointmentDoc;
  templates: TemplateDoc[];
  workerName: string;
  lang: 'es' | 'en';
  onClose: () => void;
  onMarkConfirmed: () => Promise<void>;
}) {
  const { appointment, templates, workerName, lang, onClose, onMarkConfirmed } = props;
  const isEn = lang === 'en';
  const initialTpl = templates.find((t) => t.isDefault) ?? templates[0] ?? BUILT_IN_TEMPLATES[0];
  const durationMin = Math.round(
    (appointment.endTime.getTime() - appointment.startTime.getTime()) / 60000
  );
  const [selectedId, setSelectedId] = useState(initialTpl.id);
  const [markConfirmed, setMarkConfirmed] = useState(shouldAutoConfirmTemplate(initialTpl.id));
  const [message, setMessage] = useState(() =>
    renderTemplate(initialTpl.body, {
      clientName: appointment.clientName,
      serviceTitle: appointment.title,
      startTime: appointment.startTime,
      durationMinutes: durationMin,
      workerName,
      lang,
    })
  );

  const waUrl = buildWhatsAppUrl(appointment.clientPhoneE164, message);

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal stack" onClick={(e) => e.stopPropagation()}>
        <h2 style={{ margin: 0 }}>{isEn ? 'Send WhatsApp message' : 'Enviar por WhatsApp'}</h2>
        <div className="row">
          {templates.map((tpl) => (
            <button
              key={tpl.id}
              type="button"
              className={`chip ${selectedId === tpl.id ? 'selected' : ''}`}
              onClick={() => {
                setSelectedId(tpl.id);
                setMarkConfirmed(shouldAutoConfirmTemplate(tpl.id));
                setMessage(
                  renderTemplate(tpl.body, {
                    clientName: appointment.clientName,
                    serviceTitle: appointment.title,
                    startTime: appointment.startTime,
                    durationMinutes: durationMin,
                    workerName,
                    lang,
                  })
                );
              }}
            >
              {tpl.name}
            </button>
          ))}
        </div>
        <textarea
          className="textarea"
          value={message}
          onChange={(e) => setMessage(e.target.value)}
        />
        <label className="row" style={{ cursor: 'pointer' }}>
          <input
            type="checkbox"
            checked={markConfirmed}
            onChange={(e) => setMarkConfirmed(e.target.checked)}
          />
          <span>
            {isEn ? 'Mark as confirmed on send' : 'Marcar como confirmada al enviar'}
          </span>
        </label>
        <div className="row" style={{ justifyContent: 'flex-end' }}>
          <button type="button" className="btn" onClick={onClose}>
            {isEn ? 'Cancel' : 'Cancelar'}
          </button>
          {waUrl && (
            <a
              href={waUrl}
              target="_blank"
              rel="noopener noreferrer"
              className="btn btn-primary"
              style={{ textDecoration: 'none' }}
              onClick={() => {
                if (markConfirmed) void onMarkConfirmed();
                onClose();
              }}
            >
              {isEn ? 'Open WhatsApp Web' : 'Abrir WhatsApp Web'}
            </a>
          )}
        </div>
      </div>
    </div>
  );
}
