// Configuración pública de Supabase. La "anon key" es pública por diseño:
// la seguridad la dan las políticas RLS de supabase/migrations.
// Si se deja vacío, la app funciona sólo en modo local (localStorage).
window.DC_CONFIG = {
  supabaseUrl: '',
  supabaseAnonKey: ''
};
