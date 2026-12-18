# Known limitations and future development

NoticeHub is macOS-local. There is no push backend, remote acknowledgment, evidence of compliance, central history or tenant management. macOS controls display, privacy and Focus. Queue authentication proves a local root sender, not a particular MDM service, and protects integrity rather than confidentiality. Delivery is not guaranteed exactly once. Local history has a 50-entry limit.

NoticeHub does not install updates, restart a Mac, or execute an arbitrary command, URL or script. Addigy data can differ briefly from Self Service; its live pending-update workflow is still awaiting a tester with an eligible update. The SupportApp badge is shared across its extensions and refresh is not instantaneous.

The initial independent universal installer was tested interactively on Apple silicon. The Intel slices and CI build are not an Intel runtime verification. A distinct-version upgrade from the first independent release remains a test for the [next independent release](Installation.md#validate-an-upgrade).

Future options (not scheduled or implemented): a confirmed restart action, additional reviewed fixed MDM actions, managed reporting after defining privacy and delivery requirements, and mobile clients with a separate secure transport. New actions require input validation, platform permission review and pilot tests.
