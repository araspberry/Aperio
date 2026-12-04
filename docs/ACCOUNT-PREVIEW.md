# Account save feedback — 2026-11-08

The iOS Account name button now changes from **Save name** to **✓ Name saved** only after `PersonalStore.update` finishes without a reported error. The name field reflects the trimmed, length-limited saved value; editing to a different value restores **Save name**. Saving also dismisses the keyboard and posts a VoiceOver announcement. Existing save-failure alerts remain in place.

Debug simulator build succeeded (`/tmp/aperio-account-name-confirmation-build.log`). Manually entered the sample name “Preview” and clicked Save name in the iPhone 17 Pro simulator; visually confirmed the checkmark and Name saved button. Used the isolated UI-test data store. No automated test added for this small UI feedback change. VoiceOver audio and a simulated storage failure were not tested.

Preview only, included with the pending iOS changes. Version/build remains 2.0.2 (33); no package, archive, or upload. Website and Android unchanged.
