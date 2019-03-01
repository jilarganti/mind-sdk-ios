
Pod::Spec.new do |s|

  s.name         = "MindAPI"
  s.version      = "0.0.2"
  s.summary      = "Mind iOS SDK is a library that provides high level object-oriented API which greatly simplifies the use of Mind API from iOS code"

  s.description  = <<-DESC
The library includes everything you need to embed video and voice communication into an existing ios-application or create a new one from scratch
                   DESC

  s.homepage     = "http://api.mind.com/"
  s.license      = "All rights reserved."
  s.author             = { "Alexander Zaytsev" => "alexander.zaytev@mind.com" }
  s.platform     = :ios, "9.0"
  s.source       = { :git => "https://bitbucket.org/alexander_zaytsev/ios.git" }
  s.swift_version = '4.2'
  s.source_files  = "MindAPI/**/*.{h,m,swift}"
  s.exclude_files = "Classes/Exclude"

  # s.framework  = "SomeFramework"
  # s.frameworks = "SomeFramework", "AnotherFramework"

  # s.library   = "iconv"
  # s.libraries = "iconv", "xml2"

  s.dependency 'RxSwift', '~> 4.4.1'
  s.dependency 'Starscream', '<= 3.0.5'
  s.dependency 'RxCocoa', '~> 4.4.1'
  s.dependency 'RxStarscream', '~> 0.9'
  s.dependency 'GoogleWebRTC', '=1.1.24717'
  s.dependency 'RxAtomic'

end
