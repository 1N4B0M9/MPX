# **mpx**

**Color Scan**

QR codes are the most widely used solution for bridging physical locations to digital data. The issue is that they take time to set up and link to data, which keeps people from bridging their personal knowledge and notes from digital to the physical world. Color Scan utilizies color to create simple "QR codes" that allows anyone with a marker to create a quick "QR code" for their own personal use. This is great if someone mentions a website they like; you simply pick a color around you, scan it, and associate that color to the website, so the next time you see or create that color, it's a straight shot to the referenced website or knowledge you linked the color to. In the app, you can also see your whole color library, where you can edit the associated data. 

## **Screenshots**

![Color Scan screen](./images/ss1.png)
![Color Bookmark screen](./images/ss2.png)
![My colors library](./images/ss3.png)

![Screenshot](./images/MVVM.png)

Advanced features:

    1. Hardware Interaction (Camera): Uses the device camera via the camera plugin (CameraColorSampler).
    2. Animation: Smoothly animated "My colors" expandable bottom sheet 

**Firebase services used:**

    Firebase Authentication: Silent anonymous sign-on (signInAnonymously) so each device gets a unique uid without a login screen.

    Cloud Firestore: Stores bookmarks at users/{uid}/colors/{colorId} and streams real-time updates via .snapshots().

    Security Rules (firestore.rules): Restricts all reads and writes to the authenticated owner (request.auth != null && request.auth.uid == userId) and denies all other paths.



**Other Flutter Plugins**
    camera
    URL launcher

**Dependencies (pubspec.yaml)**
    provider (^6.1.5+1)
    camera (^0.12.2) 
    image (^4.13.1) 
    firebase_core (^5.2.0)
    firebase_auth (^7.1.0) 
    cloud_firestore (^7.2.0) 
    url_launcher (^6.3.3) 
    cupertino_icons (^1.0.8) 
    Dev dependencies: flutter_test, flutter_lints (^6.0.0)

**Run the app:**


**Flutter SDK (3.47+ / Dart ^3.13.2)**
    iOS: macOS + Xcode + CocoaPods (iOS 15.0+)
    Android: Android Studio
    A physical iPhone/Android device (or emulator with a virtual camera) to actually scan colors


    **For IOS**
        Open `ios/Runner.xcworkspace` in Xcode
        Under Runner -> Signing & Capabilities, select your Team and set a unique Bundle Identifier
        On the iPhone, enable Developer Mode (Settings -> Privacy & Security -> Developer Mode) and trust the developer certificate (Settings -> General -> VPN & Device Management)


**Firebase Setup:** create a Firebase project with Authentication -> Anonymous and Cloud Firestore enabled, and deploy firestore.rules

NOTE: These were uploaded in canvas

    Place google-services.json in android/app/ (for Android)
    Place GoogleService-Info.plist in ios/Runner/ (for iOS)

**Commands**

    git clone https://github.com/1N4B0M9/MPX.git
    cd MPX
    flutter pub get

    NOTE: Need to run on iphone as it has camera
    flutter run -d <device> 

**Testing**
    flutter test 
    flutter analyze




