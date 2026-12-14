import UIKit
import MediaPlayer
import ImageIO

// Decode a bounded square image once before handing it to the system media controls.
enum LockArt {
    static func load(_ key:String) async -> UIImage? {
        let root = API.root.appendingPathComponent("m/c/"+key)
        for url in [root,root.appendingPathExtension("t")] {
            guard !Task.isCancelled else { return nil }
            var request = URLRequest(url:url)
            request.timeoutInterval = 12
            guard let (data,response) = try? await URLSession.shared.data(for:request),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let source = CGImageSourceCreateWithData(data as CFData,nil) else { continue }
            let options:[CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                kCGImageSourceThumbnailMaxPixelSize:1024,kCGImageSourceCreateThumbnailWithTransform:true,
                kCGImageSourceShouldCacheImmediately:true]
            guard let image = CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary) else { continue }
            let side = min(image.width,image.height)
            let rect = CGRect(x:CGFloat((image.width-side)/2),y:CGFloat((image.height-side)/2),width:CGFloat(side),height:CGFloat(side))
            if let square = image.cropping(to:rect) { return UIImage(cgImage:square) }
        }
        return nil
    }
    static func media(_ image:UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize:image.size) { _ in image }
    }
}
