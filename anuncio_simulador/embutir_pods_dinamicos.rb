# Embute no app (alvo Unity-iPhone) todo framework DINAMICO que os pods trouxeram.
#
# Por que: o Podfile do Unity poe os pods no alvo UnityFramework, e o CocoaPods so copia
# framework dinamico para dentro do app quando ele esta no alvo do APLICATIVO. O build 1.56 (1)
# saiu sem AppLovinSDK, FBAudienceNetwork, InMobiSDK, MolocoSDK e MCSDKMaterialPlugin, que o
# UnityFramework exige ao abrir: o iPhone fechava o app antes da primeira tela (23/09/2026).
#
# Identifica pelo binario (nao por nome de pod), entao continua certo se o Yodo1 trocar rede.
# Roda de dentro de ios/, depois do pod install.
require 'xcodeproj'

proj = Xcodeproj::Project.open('Unity-iPhone.xcodeproj')
app = proj.targets.find { |t| t.name == 'Unity-iPhone' }
raise 'alvo Unity-iPhone nao encontrado' unless app

fase = app.copy_files_build_phases.find { |p| p.name == 'Embutir pods dinamicos' } ||
       app.new_copy_files_build_phase('Embutir pods dinamicos')
fase.symbol_dst_subfolder_spec = :frameworks
grupo = proj.main_group['PodsDinamicos'] || proj.main_group.new_group('PodsDinamicos')

def dinamico?(framework_dir)
  nome = File.basename(framework_dir, '.framework')
  bin = File.join(framework_dir, nome)
  File.file?(bin) && `file -b "#{bin}"`.include?('dynamically linked')
end

embutidos = []
Dir.glob('Pods/**/*.xcframework').sort.each do |xcf|
  fatia = Dir.glob("#{xcf}/ios-*/*.framework").find { |f| !f.include?('simulator') }
  next unless fatia && dinamico?(fatia)
  embutidos << xcf
end
Dir.glob('Pods/**/*.framework').sort.each do |fw|
  next if fw.include?('.xcframework/') || fw.include?('simulator')
  embutidos << fw if dinamico?(fw)
end

ja = fase.files_references.map { |r| r.path }
embutidos.uniq.each do |caminho|
  next if ja.include?(caminho)
  ref = grupo.new_reference(caminho)
  ref.source_tree = 'SOURCE_ROOT'
  arquivo = fase.add_file_reference(ref)
  arquivo.settings = { 'ATTRIBUTES' => ['CodeSignOnCopy', 'RemoveHeadersOnCopy'] }
  puts "embutido: #{caminho}"
end
proj.save
puts "total de frameworks dinamicos embutidos: #{embutidos.uniq.size}"
