# Thread stress tests

Reproducers for `docs/threading.md`. They need the sibling module `tigr_thread`
(`--path <tigr_thread>`), are not part of the module test run, and **s1 and s4
are expected to crash**: they show what happens when threads share DaoMaiUI
objects. Build line:

    daomai build tests\stress\sN_x.tg --path <repo> --path <tigr_thread> --target windows-x64 -o x.exe

| File | What it shows |
| --- | --- |
| s0_control_atomic.tg | control: raw atomics from many threads are exact |
| s1_shared_managed.tg | UNSAFE: threads sharing WebStateStore / UiInput / lists / strings |
| s2_win32_post.tg | raw PostMessageW and UiWindow.post_* from threads (post_after loses messages) |
| s3_debug_host.tg, s3_clients.ps1 | the debug server under many TCP clients (safe: runs on the UI thread) |
| s4_private_ui_per_thread.tg | UNSAFE: one Ui per thread still shares _DSS |
| s5_text_measure.tg | measuring built-in text from threads |
| s6_cmd_queue.tg | the command queue alone, 8-128 producers, a 64-slot ring |
| s7_bridge_host.tg, s7_bridge_clients.ps1 | a stalled client blocks WebMcpBridge.serve_once |
| s8_window_workers.tg | the supported path: workers -> dui_post_command -> UiWindow.poll |
| run.ps1, run_final.ps1 | repeat runners with a timeout |