# jk_bottom_navigation example

Demo app for [`jk_bottom_navigation`](../README.md). It has four tabs (Chats, Calls, Contacts and Settings), a search button, and long, colourful lists so you can see the glass while scrolling.

The **Settings** tab toggles these options live:

- `changePageWhileDragging`
- `showSearchButton`
- the Chats badge
- the accent colour

```sh
flutter run
```

On Android the app compiles against API 37.2, which the Compose BOM requires (see `android/app/build.gradle.kts`).
