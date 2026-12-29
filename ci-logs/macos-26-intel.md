## ios build failed: macos-26-intel (run 52433268767)

disk: /dev/disk1s5s1   325Gi    12Gi   127Gi     9%    459k  1.3G    0%   /

xcode: Xcode 26.6 Build version 17F113 

cocoapods: 1.17.0

flutter: Flutter 3.24.5 • channel stable • https://github.com/flutter/flutter.git

```
Warning: Building for device with codesigning disabled. You will have to manually codesign before deploying to device.
Building com.alielian.appflutter for device (ios-release)...
Running pod install...                                            146.7s
Running Xcode build...                                          
Xcode build done.                                           102.5s
Failed to build iOS app
Swift Compiler Error (Xcode): 'connectedScenes' is only available in iOS 13.0 or newer
/Users/runner/.pub-cache/hosted/pub.dev/screen_protector-1.5.3/ios/Classes/FlutterRootViewResolver.swift:18:53

Swift Compiler Error (Xcode): 'UIWindowScene' is only available in iOS 13.0 or newer
/Users/runner/.pub-cache/hosted/pub.dev/screen_protector-1.5.3/ios/Classes/FlutterRootViewResolver.swift:19:33

Encountered error while building for device.
```
