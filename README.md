# Lux

Designed and programmed by Michael Sanchez for Revolut.

An iPhone app for a high-end smart home, made for a UI/UX case study. It's written in SwiftUI and runs on a sample home, so there's nothing to connect or sign in to.

## Run it

You need a Mac with Xcode 26 or later. There are no packages to install.

1. Get the code. On GitHub, press Code, then Download ZIP.
2. Open `Lux.xcodeproj`.
3. Pick an iPhone simulator with iOS 26 at the top of the window.
4. Press Run.

If the build stops and says the Metal Toolchain is missing, install it once with this command, then press Run again. The glowing orb is drawn with it.

```
xcodebuild -downloadComponent MetalToolchain
```

To put it on your own iPhone, choose your team under Signing & Capabilities and change the bundle identifier to one of your own.

## Try this

- **Set up the home.** Type a name and any address, then swipe up to connect everything. You only see this once. Settings has "Set up again".
- **Move between rooms.** Swipe through the cards, then swipe up to turn them into a row of circles.
- **Change a light.** Tap a device and drag the slider on the right.
- **Make a scene.** Tap the plus on the Scenes card. It names itself from the time you pick.
- **Check the cameras.** Tap the shield, then a camera, then something in its activity to see the clip.
- **Ask Lux.** Tap the orb at the bottom right and type or talk. Good ones to start with:
  - Why is the bathroom using so much power?
  - Turn off the kitchen
  - Who came to the door today?
  - How warm is it?

Rooms, devices and scenes go back to the sample home each time you open the app. Your name and address stay.

## How it's put together

| Folder | What's in it |
| --- | --- |
| `Lux/App` | Where it starts, and how the screens hand over to each other |
| `Lux/Model` | The home, its rooms, devices, scenes and alerts, and how Lux answers |
| `Lux/Features` | One folder for each part of the app |
| `Lux/Design` | Colors, type, motion, shaders and the shared controls |

- `Model/SampleHouse.swift` is the sample home. Change it and the whole app follows.
- `Model/Answers.swift` works out the answers from the home itself. Questions aren't sent to an AI service.
- `Design/Shaders.metal` draws the orb and its light.

## See another time of day

The scenes follow the clock. To start at a set time, add these under Product, Scheme, Edit Scheme, Run, Arguments:

- `-clock 1220` starts at 8:20 PM, in minutes past midnight.
- `-clockRate 60` makes a minute pass every second.

They work in the Debug build, which is what Run uses.

## Font

Urbanist, under the SIL Open Font License. The license is in `Lux/Fonts/OFL.txt`.
