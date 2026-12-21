/// The name of the app, the same in every language.
const appName = 'El Patrón';

/// The address of the Supabase project, by default the local one.
const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'http://127.0.0.1:54321',
);

/// The publishable key of the project. It is public by design: the policies of
/// the database are what protects the data.
const supabaseKey = String.fromEnvironment('SUPABASE_KEY');
