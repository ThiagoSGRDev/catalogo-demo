# Ticket para o suporte do Supabase (rascunho — enviar pelo painel do projeto)

**Assunto:** Temporary lift of the storage-quota restriction so we can migrate our files out (no upgrade)

**Projeto:** `qqoepslbisxpswabrkqe` (catalogo-demo) — região sa-east-1 — plano Free

Hello,

Our project is restricted with `exceed_storage_size_quota`. Since the restriction started, every request to the project gateway returns HTTP 402 — REST, Auth, Storage (including public object URLs) and Edge Functions — so we cannot read our own files.

- Storage in use: 12,272 objects, about 2.13 GB (Free quota: 1 GB).
- We have decided **not to upgrade**. We are moving all images to an external object store (Cloudflare R2). The Postgres database is unaffected and stays on Supabase.
- To finish, we need the project to be readable for a short window; a read-only window is enough.

**Request:** please lift the restriction (or grant a grace period) for **7 days**, so we can:
1. download/copy the files out of Storage;
2. then delete the objects from Storage ourselves.

After step 2 the usage will fall below 1 GB. We do not need the quota raised, and we are not asking for a plan change.

If a temporary lift is not possible, please tell us an alternative way to export the Storage objects (for example, a one-time bulk export, or read-only access to Storage while the restriction remains).

Thank you.
