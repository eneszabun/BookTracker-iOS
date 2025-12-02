platform :ios, '14.0'

project 'BookTracker-iOS/BookTracker-iOS.xcodeproj'

target 'BookTracker-iOS' do
  pod 'Firebase/Core'
  pod 'Firebase/Auth'
  pod 'Firebase/Firestore'
  pod 'Firebase/Storage'
  pod 'Firebase/RealtimeDatabase'
  pod 'GoogleSignIn'
  
  post_install do |installer|
    installer.pods_project.targets.each do |target|
      flutter_post_install(installer) if respond_to?(:flutter_post_install)
    end
  end
end
