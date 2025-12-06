#!/bin/bash

PROJECT_NAME="BookTracker-iOS"
PROJECT_PATH="/Users/enessefazabun/Codes/BookTracker-iOS"

# Xcode proje klasörünü oluştur
mkdir -p "${PROJECT_PATH}/${PROJECT_NAME}.xcodeproj"

# project.pbxproj dosyasını oluştur
cat > "${PROJECT_PATH}/${PROJECT_NAME}.xcodeproj/project.pbxproj" << 'PBXPROJ'
// !$*UTF8*$!
{
	archiveVersion = 1;
	classes = {
	};
	objectVersion = 56;
	objects = {
	};
	rootObject = 0000000000000000000000000000000001 /* Project object */;
}
PBXPROJ

# xcconfig dosyasını oluştur
mkdir -p "${PROJECT_PATH}/${PROJECT_NAME}.xcodeproj/xcshareddata/xcschemes"

cat > "${PROJECT_PATH}/${PROJECT_NAME}.xcodeproj/project.xcworkspace/contents.xcworkspacedata" << 'XCWORKSPACE'
<?xml version="1.0" encoding="UTF-8"?>
<Workspace version = "1.0">
   <FileRef location = "group:">
   </FileRef>
</Workspace>
XCWORKSPACE

echo "Xcode proje yapısı oluşturuldu: $PROJECT_NAME"
