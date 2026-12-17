import plistlib, pathlib, zipfile, sys
def info(p):
    return plistlib.loads((p/'Info.plist').read_bytes())
app = pathlib.Path('Payload/azooKey.app')
ext = app/'PlugIns/Keyboard.appex'
assert info(ext)['NSExtension']['NSExtensionPointIdentifier']=='com.apple.keyboard-service'
assert info(ext)['CFBundleIdentifier'].startswith(info(app)['CFBundleIdentifier']+'.')
for path in (app,ext):
    assert (path/info(path)['CFBundleExecutable']).stat().st_size > 1024
with zipfile.ZipFile(sys.argv[1]) as z:
    assert z.testzip() is None
    for path in (app,ext):
        assert str(path/info(path)['CFBundleExecutable']) in z.namelist()
print('Verified keyboard extension and app')
