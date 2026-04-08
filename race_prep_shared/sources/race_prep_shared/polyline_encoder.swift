import CoreLocation

/// Encodes and decodes GPS coordinates using the Google Encoded Polyline Algorithm.
/// Precision: 5 decimal places (~1 meter accuracy).
/// Shared across the main app target and the widget extension target.
public enum PolylineEncoder {

    // MARK: - Encoding

    /// Encodes an array of coordinates into a Google Encoded Polyline string.
    public static func encode(_ coordinates: [CLLocationCoordinate2D]) -> String {
        var result = ""
        var prevLat = 0
        var prevLng = 0

        for coordinate in coordinates {
            let lat = Int(round(coordinate.latitude * 1e5))
            let lng = Int(round(coordinate.longitude * 1e5))
            result += encodeValue(lat - prevLat)
            result += encodeValue(lng - prevLng)
            prevLat = lat
            prevLng = lng
        }
        return result
    }

    private static func encodeValue(_ value: Int) -> String {
        var v = value < 0 ? ~(value << 1) : (value << 1)
        var encoded = ""
        while v >= 0x20 {
            let chunk = (0x20 | (v & 0x1F)) + 63
            encoded.append(Character(UnicodeScalar(chunk)!))
            v >>= 5
        }
        encoded.append(Character(UnicodeScalar(v + 63)!))
        return encoded
    }

    // MARK: - Decoding

    /// Decodes a Google Encoded Polyline string back to an array of coordinates.
    public static func decode(_ encoded: String) -> [CLLocationCoordinate2D] {
        var coordinates: [CLLocationCoordinate2D] = []
        var index = encoded.startIndex
        var lat = 0
        var lng = 0

        while index < encoded.endIndex {
            lat += decodeChunk(encoded, index: &index)
            lng += decodeChunk(encoded, index: &index)
            coordinates.append(
                CLLocationCoordinate2D(latitude: Double(lat) / 1e5, longitude: Double(lng) / 1e5)
            )
        }
        return coordinates
    }

    private static func decodeChunk(_ encoded: String, index: inout String.Index) -> Int {
        var result = 0
        var shift = 0
        var byte: Int
        repeat {
            byte = Int(encoded[index].asciiValue!) - 63
            index = encoded.index(after: index)
            result |= (byte & 0x1F) << shift
            shift += 5
        } while byte >= 0x20
        return (result & 1) != 0 ? ~(result >> 1) : (result >> 1)
    }
}
