### v2.1
- Внедрена оптимизация уже открытых TCP-сокетов (`PUT_DIVERT`, `-m socket`) для снижения нагрузки на CPU и батарею.
- Добавлено исключение системных процессов (`UID 0/1000/2000`), петли `lo` и локального трафика (`--dst-type LOCAL`) в `PUT_OUTPUT`/`PUT_PREROUTING`.
- Исправлен синтаксис конфигурации под `sing-box` v1.14+ (`default_domain_resolver`, `action: "route-options"` с `tls_fragment: true`).
