Pod::Spec.new do |spec|
  spec.name             = 'foqos_tectonic'
  spec.version          = '0.1.0'
  spec.summary          = 'Offline Tectonic XeTeX compiler for Flutter.'
  spec.description      = 'Compiles complete LaTeX documents to PDF on macOS without network access.'
  spec.homepage         = 'https://github.com/jeffasante/foqos-tectonic'
  spec.license          = { :type => 'MIT', :file => '../LICENSE' }
  spec.author           = 'Jeff'
  spec.source           = { :path => '.' }
  spec.source_files     = 'Classes/**/*'
  spec.dependency 'FlutterMacOS'
  spec.platform         = :osx, '11.0'
  spec.swift_version    = '5.0'
  spec.static_framework = true
  spec.vendored_frameworks = '../ios/FoqosTectonic.xcframework'
  spec.pod_target_xcconfig = {
    'EXCLUDED_ARCHS[sdk=macosx*]' => 'x86_64'
  }
  spec.frameworks = 'Foundation', 'CoreFoundation', 'CoreGraphics', 'CoreText'
  spec.libraries = 'c++', 'expat', 'icucore', 'z'
end
