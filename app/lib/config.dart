/// The name of the app, the same in every language.
const appName = 'El Patrón';

/// The address of the Supabase project, by default the hosted one.
const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://iacmtndpgbkyidhsgbel.supabase.co',
);

/// The publishable key of the project. It is public by design: the policies of
/// the database are what protects the data.
const supabaseKey = String.fromEnvironment(
  'SUPABASE_KEY',
  defaultValue: 'sb_publishable_EvmA7ka4mLHhu_7BCx5HvA_0ELNFp32',
);
