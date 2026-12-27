# Security policy

## Supported versions

Security fixes are made against the latest code on the default branch. There are no separate release branches at this time.

## Reporting a vulnerability

Please do not report vulnerabilities in public issues, discussions, or pull requests. If GitHub Private vulnerability reporting is enabled for this repository, use the **Report a vulnerability** option on the repository's Security page. Otherwise, contact the repository maintainers privately through GitHub and ask for a secure reporting channel before sending sensitive details.

Include a concise description, affected component or commit, impact, and reproduction steps when safe to share. Do not include real user data, credentials, or active tokens. The maintainers will acknowledge the report, investigate it, and coordinate a fix and disclosure with the reporter.

## Client configuration

ResoDeck client apps use only a Supabase publishable key with row-level security. Never put Supabase `service_role` or secret keys in the repository, browser environment variables, or distributed apps. Keep local `.env.local` and `Supabase.local.xcconfig` files untracked.
