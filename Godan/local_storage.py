"""Prepare an isolated trial build without requiring App Group provisioning."""
import pathlib, re
P = pathlib.Path
for root in ['AzooKeyCore/Sources', 'Keyboard', 'MainApp']:
    for path in P(root).rglob('*.swift'):
        src = path.read_text()
        s = re.sub(r'FileManager\.default\.containerURL\(forSecurityApplicationGroupIdentifier: (?:Self|SharedStore)\.appGroupKey\)',
                   'FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first',src)
        s = re.sub(r'UserDefaults\(suiteName: (?:Self|SharedStore)\.appGroupKey\)!','UserDefaults.standard',s)
        s = s.replace('DevEn3.azooKey.keyboard','dev.godantrial.azooKey.keyboard')
        if s != src: path.write_text(s)
p = P('azooKey.xcodeproj/project.pbxproj')
s = p.read_text()
assert 'DevEn3.azooKey.keyboard' in s
p.write_text(s.replace('DevEn3.azooKey','dev.godantrial.azooKey'))
# Keep the reading visible and cursor-editable until conversion is requested.
p = P('AzooKeyCore/Sources/AzooKeyUtils/KeyboardSetting/BoolKeyboardSetting.swift')
s = p.read_text()
before, after = s.split('public struct LiveConversionInputMode:', 1)
p.write_text(before + 'public struct LiveConversionInputMode:' +
             after.replace('public static let defaultValue = true', 'public static let defaultValue = false', 1))
