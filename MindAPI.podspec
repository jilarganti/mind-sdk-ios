Pod::Spec.new do |spec|

  spec.name             = "MindAPI"
  spec.version          = "1.0.0-SNAPSHOT"
  spec.license          = { :type => "BSD 3-Clause", :file => "LICENSE" }
  spec.summary          = "Mind iOS SDK"
  spec.homepage         = "https://gitlab.com/mindlabs/api/sdk/ios"
  spec.author           = "Mind Labs"
  spec.platform         = :ios, "10.0"
  spec.source           = { :git => "https://gitlab.com/mindlabs/api/sdk/ios.git", :tag => spec.version }
  spec.source_files     = "MindAPI/**/*.{swift}"
  spec.swift_version    = "5.0"

  spec.dependency "RxSwift", "~> 4.4.1"
  spec.dependency "Starscream", "= 3.0.6"
  spec.dependency "RxCocoa", "~> 4.4.1"
  spec.dependency "RxStarscream", "~> 0.9"
  spec.dependency "GoogleWebRTC", "= 1.1.24717"
  spec.dependency "RxAtomic", "~> 4.4.1"

end
