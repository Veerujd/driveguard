import os

def replace_in_file(filepath, old_str, new_str):
    with open(filepath, 'r') as f:
        content = f.read()
    
    if old_str in content:
        content = content.replace(old_str, new_str)
        with open(filepath, 'w') as f:
            f.write(content)
        print(f"Updated {filepath}")

def main():
    base_dir = '/home/veeresh/Desktop/driveguard'
    
    # 1. Update dart files in lib/ and test/
    for root_dir in ['lib', 'test']:
        full_dir = os.path.join(base_dir, root_dir)
        if not os.path.exists(full_dir): continue
        for root, _, files in os.walk(full_dir):
            for file in files:
                if file.endswith('.dart'):
                    filepath = os.path.join(root, file)
                    replace_in_file(filepath, "package:driveguard", "package:personalproxy")
                    replace_in_file(filepath, "DriveGuard", "Personal Proxy")
                    replace_in_file(filepath, "DRIVEGUARD", "PERSONALPROXY")
                    replace_in_file(filepath, "driveguard", "personalproxy")

    # 2. Update pubspec.yaml
    pubspec_path = os.path.join(base_dir, 'pubspec.yaml')
    if os.path.exists(pubspec_path):
        replace_in_file(pubspec_path, "name: driveguard", "name: personalproxy")
        replace_in_file(pubspec_path, "DriveGuard", "Personal Proxy")

    # 3. Update AndroidManifest.xml
    manifest_path = os.path.join(base_dir, 'android/app/src/main/AndroidManifest.xml')
    if os.path.exists(manifest_path):
        replace_in_file(manifest_path, 'android:label="driveguard"', 'android:label="Personal Proxy"')
        replace_in_file(manifest_path, 'android:label="DriveGuard"', 'android:label="Personal Proxy"')

    # 4. Update Info.plist
    plist_path = os.path.join(base_dir, 'ios/Runner/Info.plist')
    if os.path.exists(plist_path):
        replace_in_file(plist_path, '<string>driveguard</string>', '<string>Personal Proxy</string>')
        replace_in_file(plist_path, '<string>DriveGuard</string>', '<string>Personal Proxy</string>')

if __name__ == '__main__':
    main()
