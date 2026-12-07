// Bir hesabın şifresini servis anahtarıyla değiştirir (ör. supabase/seed.sql'in oluşturduğu admin hesabı,
// yerel olmayan veritabanında herkesçe bilinen demo şifresiyle kalmasın diye).
//   SUPABASE_URL=… SUPABASE_SERVICE_ROLE_KEY=… NEW_PASSWORD=… node seed/set-password.mjs admin@trato.test
import { createClient } from '@supabase/supabase-js';

const [email] = process.argv.slice(2);
const { SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, NEW_PASSWORD } = process.env;
if (!email || !SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY || !NEW_PASSWORD) {
  console.error('kullanım: SUPABASE_URL=… SUPABASE_SERVICE_ROLE_KEY=… NEW_PASSWORD=… node seed/set-password.mjs <e-posta>');
  process.exit(2);
}
const admin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, { auth: { persistSession: false, autoRefreshToken: false } });
let user = null;
for (let page = 1; page <= 20 && !user; page++) {
  const { data, error } = await admin.auth.admin.listUsers({ page, perPage: 200 });
  if (error) throw error;
  user = data.users.find((u) => u.email === email) ?? null;
  if (data.users.length < 200) break;
}
if (!user) {
  console.error(`hesap bulunamadı: ${email}`);
  process.exit(1);
}
const { error } = await admin.auth.admin.updateUserById(user.id, { password: NEW_PASSWORD });
if (error) throw error;
console.log(`şifre değişti: ${email}`);
