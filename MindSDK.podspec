Pod::Spec.new do |spec|

  spec.name             = "MindSDK"
  spec.version          = "3.10.0-SNAPSHOT"
  spec.license          = { :type => "BSD 3-Clause", :file => "LICENSE" }
  spec.summary          = "Mind iOS SDK"
  spec.homepage         = "https://gitlab.com/mindlabs/api/sdk/ios"
  spec.author           = "Mind Labs"
  spec.platform         = :ios, "10.0"
  spec.source           = { :git => "https://gitlab.com/mindlabs/api/sdk/ios.git", :tag => spec.version }
  spec.source_files     = "Sources/**/*.{swift}"
  spec.swift_version    = "5.0"

  spec.dependency "Starscream", "~> 3.1.1"
  spec.dependency "PromisesSwift", "~> 1.2.12"

  spec.vendored_frameworks = "WebRTC/WebRTC.framework"

end
