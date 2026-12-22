-- How a task alerts: 'fullScreen' or 'notification', or null to follow its
-- type. Nullable without a default, because older apps do not send it.

alter table public.tasks add column alert text;
