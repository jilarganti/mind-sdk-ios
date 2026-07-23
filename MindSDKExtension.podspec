Pod::Spec.new do |spec|

  spec.name                 = "MindSDKExtension"
  spec.version              = "5.18.0-SNAPSHOT"
  spec.license              = { :type => "BSD 3-Clause", :file => "LICENSE" }
  spec.summary              = "Mind iOS SDK"
  spec.homepage             = "https://gitlab.com/mindlabs/api/sdk/ios"
  spec.author               = ""
  spec.platform             = :ios, "12.0"
  spec.source               = { :git => "https://gitlab.com/mindlabs/api/sdk/ios.git", :tag => spec.version }
  spec.swift_version        = "5.0"
  spec.source_files         = "Sources/ScreenExtension.swift", "Sources/ScreenExtensionLifecycle.{h,m}"
  spec.public_header_files  = "Sources/ScreenExtensionLifecycle.h"

end
