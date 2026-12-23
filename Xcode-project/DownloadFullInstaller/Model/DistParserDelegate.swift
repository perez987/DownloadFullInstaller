//
//  DistParserDelegate.swift
//
//  Created by Armin Briegel on 2021-06-15
//

import Foundation

#if canImport(FoundationXML)
    import FoundationXML
#endif

class DistParserDelegate: NSObject, XMLParserDelegate {
    enum Elements: String {
        case pkgref = "pkg-ref"
        case auxinfo
        case key
        case string
        case title
    }

    var osName = String()
    var title = String()
    var buildVersion = String()
    var productVersion = String()
    var installerVersion = String()

    private var elementName = String()
    private var parsingAuxinfo = false
    private var currentKey = String()
    private var currentString = String()

    func parserDidEndDocument(_: XMLParser) {
        // Legacy distributions use a localization key instead of a literal title.
        if title == "SU_TITLE" {
            title = nameOS[String(buildVersion.prefix(2))] ?? osName
        }
    }

    func parser(
        _: XMLParser,
        didStartElement elementName: String,
        namespaceURI _: String?,
        qualifiedName _: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        switch Elements(rawValue: elementName) {
        case .pkgref:
            let id = attributeDict["id"]
            if id == "InstallAssistant" || id == "InstallESDDmg",
                let version = attributeDict["version"]
            {
                installerVersion = version
                osName = nameOS[String(version.prefix(2))] ?? "macOS"
            }
        case .auxinfo:
            parsingAuxinfo = true
        case .key:
            currentKey = String()
        case .string:
            currentString = String()
        case .title, nil:
            break
        }

        self.elementName = elementName
    }

    func parser(
        _: XMLParser,
        didEndElement elementName: String,
        namespaceURI _: String?,
        qualifiedName _: String?
    ) {
        switch Elements(rawValue: elementName) {
        case .auxinfo:
            parsingAuxinfo = false
        case .string:
            switch currentKey {
            case "BUILD", "macOSProductBuildVersion":
                buildVersion = currentString
            case "VERSION", "macOSProductVersion":
                productVersion = currentString
            default:
                break
            }
        default:
            break
        }
    }

    func parser(_: XMLParser, foundCharacters string: String) {
        let data = string.trimmingCharacters(
            in: CharacterSet.whitespacesAndNewlines
        )

        if !data.isEmpty {
            if elementName == Elements.title.rawValue {
                title += data
            } else if elementName == Elements.key.rawValue, parsingAuxinfo {
                currentKey += data
            } else if elementName == Elements.string.rawValue, parsingAuxinfo {
                currentString += data
            }
        }
    }
}
