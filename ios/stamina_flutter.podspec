Pod::Spec.new do |s|
  s.name             = 'stamina_flutter'
  s.version          = '1.1.0'
  s.summary          = 'STAMINA attribution SDK for Flutter (bridge to StaminaKit).'
  s.description      = 'Thin Flutter bridge to the native STAMINA SDKs: install attribution, sessions, revenue per acquisition source.'
  s.homepage         = 'https://getstamina.io'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'STAMINA' => 'contact@getstamina.io' }
  s.source           = { :path => '.' }
  s.source_files     = 'stamina_flutter/Sources/stamina_flutter/**/*.swift'
  s.dependency 'Flutter'
  s.dependency 'StaminaKit', '~> 1.2'
  s.platform = :ios, '15.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.9'
end
