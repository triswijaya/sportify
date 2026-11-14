# Accessibility

What is checked, what was fixed, and what is known to fall short.

## Checked by tests

`app/test/accessibility_test.dart` opens each main screen (sign in, the intro, profile, swipe, open play, chat and the
squat coach) and runs three Flutter guidelines on it:

- **Android tap target**: every tappable thing is at least 48 by 48 logical pixels.
- **iOS tap target**: at least 44 by 44.
- **Labelled tap target**: every tappable thing has a name a screen reader can say.

The first run found five problems, all fixed without moving anything on screen:

| Screen | Problem | Fix |
|---|---|---|
| Sign in | "More options" was 27 tall, "Create Account" and "Log In" 39 | A 48 tall touch area; the gaps around them shrank by the same amount, so the text stays where it was |
| Open play | The search field and the filter button were 46 | 48 |
| Open play | The Join button was 31 tall | The button looks the same; the touch area around it is 48 |

One test is skipped: the Android tap target check on the profile screen. The test font is as wide as it is tall, which
makes the Edit Profile button wider than its room, so the page shrinks it by half a percent and it reads as 47.7. With a
real font it is not scaled.

## Known to fall short

- **Text contrast is not enforced.** The palette comes from the first version of the app, and some pairs are below the
  4.5 to 1 that WCAG asks for small text: the white "Join" label on the green gradient measures about 2.5 to 1. The sign
  in text sits on a photograph, which a widget test cannot measure. Fixing it means changing the palette, which is a
  design decision of its own.
- **Large text.** Screens limit the text scale to 1.3 so fixed-size controls keep their shape. A person who sets a larger
  size still gets 1.3.
- **Screen reader order and wording** were checked by the labels above, not by using the app with TalkBack or VoiceOver.
  That has not been done.
