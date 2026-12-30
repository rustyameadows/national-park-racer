import SwiftUI
import ImageIO

/// A fixed five-column focus graph sits under the animated tiles. Growing a
/// tile never changes which course is one press up, down, left or right.
struct CourseWindow {
    static let columns = Course.columns
    static let rows = Course.rows
    let range:Range<Int>
    let selected:Int
    let count:Int
    let gap:CGFloat = 20
    let width:CGFloat = 1816
    let height:CGFloat

    init(_ selected:Int,page:SelectionPage,extra:CGFloat=0) {
        self.selected=selected; count=page.count; range=page.range
        height=702+extra
    }

    func rect(_ index:Int) -> CGRect {
        let cols=Self.columns
        let active=(selected-range.lowerBound)%cols, col=(index-range.lowerBound)%cols, row=(index-range.lowerBound)/cols
        let selectedRow=(selected-range.lowerBound)/cols
        let cell=(width-gap*CGFloat(cols))/CGFloat(cols+1)
        let dx=cell+gap
        let x=dx*CGFloat(col+(col>active ? 1:0))
        let dy=(height+gap)/CGFloat(Self.rows)
        let expanded=col==active
        let w=expanded ? cell+dx:cell
        if !expanded { return CGRect(x:x,y:dy*CGFloat(row),width:w,height:dy-gap) }
        let small=(height-2*gap)*0.175
        let big=height-2*gap-2*small
        let y=CGFloat(row)*(small+gap)+(row>selectedRow ? big-small:0)
        return CGRect(x:x,y:y,width:w,height:row==selectedRow ? big:small)
    }
}

extension DeskArt {
    /// Avoid decoding fifteen full-size regional images each time focus moves.
    /// The hero uses the full photograph, the grid has its own bounded cache.
    private static let courseCache:NSCache<NSString,NSImage> = {
        let cache=NSCache<NSString,NSImage>()
        cache.countLimit=25
        cache.totalCostLimit=92*1024*1024
        return cache
    }()
    static func thumbnail(_ file:String) -> Image {
        if let image=courseCache.object(forKey:file as NSString) { return Image(nsImage:image) }
        let url=folder.appendingPathComponent(file)
        let options:[CFString:Any] = [kCGImageSourceThumbnailMaxPixelSize:1280,
                                     kCGImageSourceCreateThumbnailFromImageAlways:true,
                                     kCGImageSourceCreateThumbnailWithTransform:true]
        guard let src=CGImageSourceCreateWithURL(url as CFURL,nil),
              let bitmap=CGImageSourceCreateThumbnailAtIndex(src,0,options as CFDictionary) else { return artwork(file) }
        let image=NSImage(cgImage:bitmap,size:NSSize(width:bitmap.width,height:bitmap.height))
        courseCache.setObject(image,forKey:file as NSString,cost:bitmap.bytesPerRow*bitmap.height)
        return Image(nsImage:image)
    }
}

/// Balance a long park name at a word boundary before fitting it to a sign.
func placeLines(_ value:String, limit:Int) -> String {
    let text=value.uppercased()
    guard text.count>limit else { return text }
    let words=text.split(separator:" ")
    guard words.count>1 else { return text }
    let middle=(1..<words.count).min { a,b in
        func score(_ i:Int)->Int {
            abs(words.prefix(i).joined(separator:" ").count-words.dropFirst(i).joined(separator:" ").count)
        }
        return score(a)<score(b)
    } ?? 1
    return words.prefix(middle).joined(separator:" ")+"\n"+words.dropFirst(middle).joined(separator:" ")
}

struct SunsetCourses:View {
    let state:Dashboard
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body:some View {
        let course=Course.all[state.focus]
        ZStack {
            Sunset.panel
            SunsetStage { height in
                let grid=CourseWindow(state.focus,page:state.courses,extra:height-1080)
                VStack(spacing:0) {
                    CourseBanner(course:course,catalog:state.outings.trips.catalog,back:state.goBack)
                        .overlay(alignment:.bottomTrailing) {
                            if grid.range.count < grid.count {
                                SunsetPager(page:state.courses,size:24,change:state.turnCourses)
                                    .padding(.horizontal,13).padding(.vertical,5)
                                    .background(Sunset.plum.opacity(0.94),in:Capsule())
                                    .padding(.trailing,48).padding(.bottom,20)
                            }
                        }
                    Spacer().frame(height:33)
                    HStack(spacing:26) {
                        ZStack(alignment:.topLeading) {
                            ForEach(grid.range,id:\.self) { i in
                                let box=grid.rect(i)
                                Choice(state,i) {
                                    CourseTile(course:Course.all[i],selected:i==state.focus,rect:box)
                                }.frame(width:box.width,height:box.height)
                                    .position(x:box.midX,y:box.midY)
                                    .zIndex(i==state.focus ? 1:0)
                                    .accessibilityLabel(Course.all[i].title+", "+Course.all[i].region)
                            }
                        }.frame(width:grid.width,height:grid.height)
                        let amount=CGFloat(grid.range.count)/CGFloat(grid.count)
                        ZStack(alignment:.top) {
                            Capsule().fill(Sunset.birch.opacity(0.18))
                            Capsule().fill(Sunset.marigold).frame(height:grid.height*amount)
                                .offset(y:grid.height*CGFloat(grid.range.lowerBound)/CGFloat(grid.count))
                        }.frame(width:8,height:grid.height)
                    }.offset(x:11)
                        .animation(reduce ? nil:Sunset.move,value:state.focus)
                    Spacer(minLength:0)
                }.frame(width:1920,height:height)
            }
        }.clipped()
    }
}

private extension Course {
    /// The arch in the live Sunset Crater grid capture sits high in the sky.
    /// Keep it in view when the selected tile turns its neighbors into strips.
    var photoAnchor:Alignment { code == "SUCR" ? .top:.center }
}

private struct CourseBanner:View {
    let course:Course
    let catalog:RoadCatalog?
    let back:()->Void
    private var landscape:Int {
        if let trip=catalog?.trips.firstIndex(where:{ $0.stops.contains { $0.race==course.code } }) {
            return trip
        }
        // Standalone races share a landscape, not an itinerary.
        switch course.code {
        case "MORA","ROMO","LAVO": return 7
        case "ACAD": return 4
        case "WHSA","SUCR": return 0
        default: return 5
        }
    }
    var body:some View {
        ZStack(alignment:.leading) {
            Sunset.plum
            RoadPrint(region:landscape).frame(width:818,height:360)
                .mask(LinearGradient(stops:[.init(color:.clear,location:0.02),
                      .init(color:.black,location:0.58)],startPoint:.leading,endPoint:.trailing))
                .offset(x:396,y:30)
            HStack(spacing:0) {
                Spacer()
                artwork(course.photo).resizable().scaledToFill().frame(width:855,height:300,alignment:course.photoAnchor).clipped()
                    .clipShape(BannerCut())
                    .overlay { BannerCut().stroke(Sunset.marigold,lineWidth:6) }
            }
            VStack(alignment:.leading,spacing:2) {
                Button(action:back) {
                    HStack(spacing:17) {
                        SunsetIcon("Race",57)
                        Text("All races").font(Sunset.action(43))
                    }.foregroundStyle(Sunset.birch)
                }.buttonStyle(SunsetPress()).accessibilityLabel("Back to race setup")
                let title=placeLines(course.title,limit:13)
                SunsetTitle(text:title,size:title.contains("\n") ? 83:139,lines:title.contains("\n") ? 2:1)
                    .fixedSize(horizontal:false,vertical:false)
                    .frame(width:944,height:151,alignment:.leading)
                HStack(spacing:14) {
                    Text(course.region).font(Sunset.action(31)).foregroundStyle(Sunset.marigold)
                    Circle().fill(Sunset.apricot).frame(width:7,height:7)
                    Text(course.trail).font(Sunset.sans(31))
                }.lineLimit(1).minimumScaleFactor(0.65).frame(maxWidth:970,alignment:.leading)
            }.padding(.leading,54)
        }.frame(width:1920,height:300).clipped()
    }
    private struct BannerCut:Shape {
        func path(in r:CGRect) -> Path {
            var p=Path()
            p.move(to:CGPoint(x:49,y:-8)); p.addLine(to:CGPoint(x:r.maxX+9,y:-8))
            p.addLine(to:CGPoint(x:r.maxX+9,y:r.height+8)); p.addLine(to:CGPoint(x:0,y:r.height+8))
            p.closeSubpath()
            return p
        }
    }
}

private struct CourseTile:View {
    let course:Course
    let selected:Bool
    let rect:CGRect
    var body:some View {
        let short = rect.height<155
        let size:CGFloat=selected ? 55:35
        let name=short ? course.title.uppercased():placeLines(course.title,limit:selected ? 14:12)
        let shape=RoundedRectangle(cornerRadius:selected ? 27:21,style:.continuous)
        ZStack(alignment:.bottom) {
            Sunset.night
            DeskArt.thumbnail(course.photo).resizable().scaledToFill()
                .frame(width:rect.width,height:rect.height,alignment:course.photoAnchor).clipped()
            LinearGradient(stops:[.init(color:.clear,location:selected ? 0.18:0.23),
                                  .init(color:Sunset.dark.opacity(0.45),location:selected ? 0.40:0.6),
                                  .init(color:Sunset.dark.opacity(0.97),location:selected ? 0.79:1)],
                           startPoint:.top,endPoint:.bottom)
            VStack(spacing:18) {
                Text(name).font(Sunset.tile(size)).tracking(Sunset.Face.tile.tracking(size))
                    .multilineTextAlignment(.center).lineLimit(short ? 1:2).minimumScaleFactor(0.48)
                    .foregroundStyle(Sunset.birch).shadow(color:Sunset.dark,radius:3,y:2)
                    .frame(maxHeight:selected ? 124:short ? 40:80,alignment:.bottom)
                if selected { SunsetCTA(title:"Select",height:82) }
            }.padding(.horizontal,selected ? 29:14).padding(.bottom,selected ? 42:16)
        }.frame(width:rect.width,height:rect.height)
            .overlay(alignment:.topLeading) {
                if course.isStage {
                    SunsetIcon("Stage",25).padding(8)
                        .background(Sunset.plum,in:RoundedRectangle(cornerRadius:11)).padding(14)
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(selected ? Sunset.marigold:Sunset.apricot.opacity(0.5),lineWidth:selected ? 8:1.5))
    }
}
