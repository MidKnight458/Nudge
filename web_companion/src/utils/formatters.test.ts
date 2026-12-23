import { describe, expect, it } from 'vitest';
import {
  buildAppointmentsCsv,
  buildWhatsAppUrl,
  normalizeForSearch,
  renderTemplate,
  sanitizeCsvCell,
} from './formatters';
import type { AppointmentDoc, AppPreferencesDoc } from '../types';

describe('web companion utils', () => {
  it('neutralizes CSV formula injection and quotes delimiters', () => {
    expect(sanitizeCsvCell('=SUM(A1:A2)')).toBe("'=SUM(A1:A2)");
    expect(sanitizeCsvCell('+524611234567')).toBe("'+524611234567");
    expect(sanitizeCsvCell('Corte, barba "VIP"')).toBe('"Corte, barba ""VIP"""');
  });

  it('normalizes accents and casing for search', () => {
    expect(normalizeForSearch('Ána López')).toBe('ana lopez');
  });

  it('renders template placeholders including worker and duration', () => {
    const start = new Date(2026, 11, 28, 10, 30);
    const out = renderTemplate(
      'Hola {cliente}, {servicio} con {agente} a las {hora} ({duracion}).',
      {
        clientName: 'María José',
        serviceTitle: 'Consulta',
        startTime: start,
        durationMinutes: 45,
        workerName: 'Dra. Sofía',
        lang: 'es',
      }
    );
    expect(out).toContain('María José');
    expect(out).toContain('Dra. Sofía');
    expect(out).toContain('45 min');
    expect(out).not.toContain('{agente}');
  });

  it('builds safe wa.me URL and rejects invalid numbers', () => {
    expect(buildWhatsAppUrl('123', 'Hola')).toBeNull();
    expect(buildWhatsAppUrl('+52 461 123 4567', 'Hola mundo')).toBe(
      'https://wa.me/524611234567?text=Hola%20mundo'
    );
  });

  it('builds UTF-8 BOM CSV with neutralized cells', () => {
    const prefs: AppPreferencesDoc = {
      clientLabelPlural: 'Pacientes',
      clientLabelSingular: 'Paciente',
      services: [],
      schedule: { defaultSlotDurationMinutes: 30, slotMinutesFromMidnight: [], breaks: [] },
      nonWorkingPeriods: [],
      multiWorkerEnabled: false,
      workers: [],
      updatedAt: new Date(2026, 0, 1),
    };
    const appt: AppointmentDoc = {
      syncId: 's1',
      clientName: '=cmd|calc',
      clientRawPhone: '+524611234567',
      clientPhoneE164: '524611234567',
      title: 'Limpieza',
      startTime: new Date(2026, 5, 1, 10, 0),
      endTime: new Date(2026, 5, 1, 11, 0),
      reminderSent: true,
      deleted: false,
      createdAt: new Date(2026, 4, 20, 9, 0),
      lastModified: new Date(2026, 4, 20, 9, 0),
    };
    const csv = buildAppointmentsCsv([appt], prefs, 'es', new Date(2026, 5, 2));
    expect(csv.startsWith('\uFEFF')).toBe(true);
    expect(csv).toContain("'=cmd|calc");
    expect(csv).toContain('Limpieza');
  });
});
