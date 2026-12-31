import SwiftUI
import UIKit

enum ReaderGeometry {
    static func scale(_ value: CGFloat) -> CGFloat {
        value <= 1.065 ? 1 : min(4,value)
    }
    static func offset(_ point: CGPoint, size: CGSize, window: CGSize, scale: CGFloat) -> CGPoint {
        CGPoint(x:scale <= 1 ? 0 : min(max(0,point.x),max(0,size.width * scale-window.width)),
                y:min(max(0,point.y),max(0,size.height * scale-window.height)))
    }
}

struct ChapterCanvas: UIViewRepresentable {
    let urls:[URL?]
    let page:Int
    let jump:UUID
    let key:String
    let vertical:Bool
    let gap:CGFloat
    let speed:Double
    let doubleTap:Bool
    let magnification:Double
    let zoomChanged:(Bool)->Void
    let onTap:()->Void
    let onPosition:(Int)->Void
    let ready:(Int)->Void
    let limit:()->Void
    let end:(Bool)->Void
    let footer:AnyView?
    var breaks:[Int:AnyView] = [:]
    var initialRatio:CGFloat? = nil
    var onBreak:(Int)->Void = {_ in}
    var onAnchor:(Int,CGFloat)->Void = {_,_ in}
    func makeUIView(context:Context)->PageViewport { PageViewport(self) }
    func updateUIView(_ view:PageViewport,context:Context){view.update(self)}
    static func dismantleUIView(_ view:PageViewport, coordinator:()){view.dispose()}
}

@MainActor final class PageViewport: UIScrollView, UIScrollViewDelegate, UIGestureRecognizerDelegate {
    private let canvas=UIView()
    private var config:ChapterCanvas
    private var frames=[CGRect]()
    private var ratios=[Int:CGFloat]()
    private var views=[Int:UIImageView]()
    private var jobs=[Int:Task<Void,Never>]()
    private var footer:UIHostingController<AnyView>?
    private var breakHosts=[Int:UIHostingController<AnyView>]()
    private var timer:Timer?
    private var lastSize=CGSize.zero
    private var changing=false, dirty=false, disposed=false, atEnd=false
    private var needsSettlement=false
    private var visibleBreakIndex:Int?
    private var wasZoomed=false
    private var lastPage:Int
    private var lastWrite:TimeInterval=0
    private var pending:(Int,CGFloat)?
    private let twice=UITapGestureRecognizer()
    init(_ c:ChapterCanvas){
        config=c;lastPage=c.page
        super.init(frame:.zero)
        accessibilityIdentifier="chapter-viewport"
        delegate=self;contentInsetAdjustmentBehavior = .never
        minimumZoomScale=1;maximumZoomScale=4;bouncesZoom=false
        showsHorizontalScrollIndicator=false;alwaysBounceHorizontal=false
        showsVerticalScrollIndicator=false;scrollsToTop=false
        addSubview(canvas)
        let once=UITapGestureRecognizer(target:self,action:#selector(toggle))
        twice.addTarget(self,action:#selector(zoomTap(_:)))
        twice.numberOfTapsRequired=2;once.require(toFail:twice)
        for tap in [once,twice]{tap.delegate=self;addGestureRecognizer(tap)}
        if let content=c.footer{
            let host=UIHostingController(rootView:content)
            host.sizingOptions = [.intrinsicContentSize];host.view.backgroundColor = .clear;canvas.addSubview(host.view);footer=host
        }
        if c.vertical {
            let saved=UserDefaults.standard.array(forKey:c.key) as? [Double]
            let ratio=saved?.count == 2 && saved?.first == Double(c.page) ? saved?[1] ?? 0 : 0
            pending=(max(0,c.page-1),c.initialRatio ?? CGFloat(ratio))
        }
        pinchGestureRecognizer?.addTarget(self,action:#selector(watchPinch(_:)))
        update(c)
    }
    required init?(coder:NSCoder){fatalError()}
    override func didMoveToWindow(){
        super.didMoveToWindow()
        if window != nil { attachHosts() }
    }
    private func attachHosts(){
        var responder:UIResponder?=self
        while let current=responder {
            if let parent=current as? UIViewController {
                for host in Array(breakHosts.values)+[footer].compactMap({$0}) where host.parent == nil {
                    parent.addChild(host);host.didMove(toParent:parent)
                };return
            };responder=current.next
        }
    }
    func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer, shouldReceive touch:UITouch)->Bool{
        // UIScrollView also uses this delegate for its pan recognizer. Only filter our own tap recognizers.
        guard gestureRecognizer is UITapGestureRecognizer else{return true}
        if touch.view is UIControl{return false}
        if breakHosts.values.contains(where:{$0.view.bounds.contains(touch.location(in:$0.view))}) {return false}
        guard let footer else{return true}
        return !footer.view.bounds.contains(touch.location(in:footer.view))
    }
    func update(_ c:ChapterCanvas){
        let jump=c.jump != config.jump, changed=c.gap != config.gap
        let appended=c.urls.count != config.urls.count
        config=c;twice.isEnabled=c.doubleTap
        for (index,content) in c.breaks {
            if let host=breakHosts[index] {host.rootView=content} else {
                let host=UIHostingController(rootView:content);host.sizingOptions=[.intrinsicContentSize];host.view.backgroundColor = .clear;canvas.addSubview(host.view);breakHosts[index]=host;dirty=true
            }
        }
        if window != nil {attachHosts()}
        if appended || dirty {dirty=true;setNeedsLayout()}
        if let content=c.footer {footer?.rootView=content}
        if jump{
            needsSettlement=false
            changing=true
            setZoomScale(1,animated:false);pending=(max(0,c.page-1),0);lastPage=c.page
            changing=false
        }
        if jump || changed {dirty=true;setNeedsLayout()}
        if c.speed>0 && timer==nil {
            timer=Timer.scheduledTimer(withTimeInterval:1/30.0,repeats:true){[weak self] _ in
                Task { @MainActor in self?.tick() }
            }
        } else if c.speed<=0 {timer?.invalidate();timer=nil}
    }
    private func tick(){
        guard window != nil,!isTracking,!isDecelerating,!isZooming,zoomScale==1 else{return}
        contentOffset.y=min(max(0,contentSize.height-bounds.height),contentOffset.y+CGFloat(10+config.speed*12)/30)
    }
    func viewForZooming(in scrollView:UIScrollView)->UIView? {canvas}
    @objc private func watchPinch(_ gesture:UIPinchGestureRecognizer){
        if gesture.state == .began { needsSettlement=false }
        if gesture.state == .cancelled || gesture.state == .failed || gesture.state == .ended {
            needsSettlement=true
            setNeedsLayout()
        }
    }
    @objc private func toggle(){config.onTap()}
    @objc private func zoomTap(_ tap:UITapGestureRecognizer){
        let animate = !UIAccessibility.isReduceMotionEnabled
        if zoomScale>1 {setZoomScale(1,animated:animate);return}
        let p=tap.location(in:canvas), factor=CGFloat(min(4,max(1.5,config.magnification)))
        let w=bounds.width/factor,h=bounds.height/factor
        zoom(to:CGRect(x:p.x-w/2,y:p.y-h/2,width:w,height:h),animated:animate)
    }
    func scrollViewDidEndZooming(_ scrollView:UIScrollView,with view:UIView?,atScale scale:CGFloat){
        settle()
    }
    func settle(){
        guard !changing,!disposed else{return}
        needsSettlement=false
        let z=ReaderGeometry.scale(zoomScale)
        let centerY=(contentOffset.y+bounds.height/2)/zoomScale
        changing=true
        if z != zoomScale {setZoomScale(z,animated:false)}
        contentOffset=ReaderGeometry.offset(CGPoint(x:contentOffset.x,y:centerY*z-bounds.height/2),size:canvas.bounds.size,window:bounds.size,scale:z)
        changing=false
        if dirty || lastSize != bounds.size {setNeedsLayout()}
        refresh()
    }
    private func firstVisible(_ y:CGFloat)->Int {
        var lo=0, hi=frames.count
        while lo < hi {
            let mid=(lo+hi)/2
            if frames[mid].maxY <= y {lo=mid+1} else {hi=mid}
        }
        return lo
    }
    private func location()->(Int,CGFloat){
        let y=max(0,contentOffset.y/zoomScale)
        if let section=breakHosts.first(where:{$0.value.view.frame.minY<=y && y<$0.value.view.frame.maxY}) {return (section.key-1,1)}
        let i=min(firstVisible(y),max(0,frames.count-1))
        guard frames.indices.contains(i) else{return (0,0)}
        return (i,max(0,min(1,(y-frames[i].minY)/max(1,frames[i].height))))
    }
    override func layoutSubviews(){
        super.layoutSubviews()
        if bounds.width>0,!isZooming {
            for host in breakHosts.values {let h=host.sizeThatFits(in:CGSize(width:bounds.width,height:10000)).height;if abs(h-host.view.frame.height)>1 {dirty=true}}
        }
        if let host=footer, bounds.width>0, !isZooming {
            let desired=max(274,host.sizeThatFits(in:CGSize(width:bounds.width,height:10000)).height)
            if abs(desired-host.view.frame.height)>1 {dirty=true}
        }
        if needsSettlement && !isZooming && !changing { settle() }
        guard !disposed,!changing,bounds.width>0,bounds.height>0,!isZooming,
              lastSize != bounds.size || dirty else{return}
        changing=true;dirty=false
        let oldY=contentOffset.y/zoomScale
        let breakAnchor=breakHosts.first{ $0.value.view.frame.minY <= oldY && oldY < $0.value.view.frame.maxY }.map{($0.key,oldY-$0.value.view.frame.minY)}
        let explicitJump=pending != nil
        let anchor=pending ?? location()
        pending=nil
        let z=zoomScale, x=contentOffset.x
        lastSize=bounds.size
        let w=bounds.width
        var y:CGFloat=0
        frames=config.urls.indices.map { i in
            if !config.vertical{return CGRect(origin:.zero,size:bounds.size)}
            let ratio=ratios[i] ?? config.urls[i].flatMap{ArtworkCache.shared.aspectRatio(for:$0)} ?? 0.56
            let rect=CGRect(x:0,y:y,width:w,height:round(w/max(0.0001,ratio)))
            y=rect.maxY+config.gap
            if let host=breakHosts[i+1] {
                let h=host.sizeThatFits(in:CGSize(width:w,height:10000)).height
                host.view.frame=CGRect(x:0,y:y,width:w,height:h);y+=h
            }
            return rect
        }
        if let host=footer {
            let h=max(274,host.sizeThatFits(in:CGSize(width:w,height:10000)).height)
            host.view.frame=CGRect(x:0,y:y,width:w,height:h);y+=h
        }
        canvas.bounds=CGRect(x:0,y:0,width:w,height:max(y,bounds.height))
        canvas.center=CGPoint(x:w*z/2,y:canvas.bounds.height*z/2)
        contentSize=CGSize(width:w*z,height:canvas.bounds.height*z)
        for (i,v) in views {v.frame=frames[i]}
        if !explicitJump,let (index,offset)=breakAnchor,let host=breakHosts[index] {
            contentOffset=ReaderGeometry.offset(CGPoint(x:x,y:(host.view.frame.minY+offset)*z),size:canvas.bounds.size,window:bounds.size,scale:z)
        } else if frames.indices.contains(anchor.0){
            let frame=frames[anchor.0]
            contentOffset=ReaderGeometry.offset(CGPoint(x:x,y:(frame.minY+frame.height*anchor.1)*z),size:canvas.bounds.size,window:bounds.size,scale:z)
        }
        changing=false;refresh()
    }
    func scrollViewDidScroll(_ scrollView:UIScrollView){refresh()}
    func scrollViewDidZoom(_ scrollView:UIScrollView){refresh();if wasZoomed != (zoomScale>1){wasZoomed=zoomScale>1;config.zoomChanged(wasZoomed)}}
    private func refresh(){
        guard !changing,!disposed,!frames.isEmpty else{return}
        let visible=convert(bounds,to:canvas)
        let extent=visible.insetBy(dx:0,dy:UserDefaults.standard.bool(forKey:"mw-data-saver") ? 0 : -min(400,visible.height*0.5))
        for i in Array(views.keys) where !extent.intersects(frames[i]){
            jobs.removeValue(forKey:i)?.cancel()
            views.removeValue(forKey:i)?.removeFromSuperview()
        }
        let start=firstVisible(extent.minY)
        for i in start..<frames.count {
            if frames[i].minY >= extent.maxY {break}
            guard views[i]==nil,frames[i].intersects(extent) else{continue}
            let v=UIImageView(frame:frames[i]);v.contentMode = .scaleAspectFit
            v.backgroundColor=UIColor(MWTheme.surface);v.isUserInteractionEnabled=true
            let spinner=UIActivityIndicatorView(style:.medium);spinner.startAnimating();v.addSubview(spinner)
            spinner.center=CGPoint(x:v.bounds.midX,y:min(120,v.bounds.midY))
            canvas.addSubview(v);views[i]=v
            jobs[i]=Task { [weak self,weak v,url=config.urls[i]] in
                do {
                    guard let url else{throw URLError(.badURL)}
                    let image=try await ArtworkCache.shared.image(from:url)
                    guard let self,let v,!Task.isCancelled,self.views[i] === v else{return}
                    v.subviews.forEach{$0.removeFromSuperview()};v.image=image;v.backgroundColor = .clear
                    v.isAccessibilityElement=true;v.accessibilityTraits = .image
                    let n=self.config.vertical ? i+1:self.config.page
                    v.accessibilityIdentifier="reader-page-\(n)";v.accessibilityLabel="Sayfa \(n)"
                    self.ratios[i]=image.size.width/max(1,image.size.height)
                    self.dirty=true;self.setNeedsLayout();self.config.ready(n)
                }catch{
                    guard let self,let v,!Task.isCancelled else{return}
                    if case ArtworkFailure.downloadLimit = error {self.config.limit()}
                    v.subviews.forEach{$0.removeFromSuperview()}
                    let button=UIButton(type:.system)
                    button.setTitle("Tekrar dene",for:.normal);button.frame=CGRect(x:0,y:50,width:v.bounds.width,height:50)
                    button.addAction(UIAction{[weak self] _ in self?.views.removeValue(forKey:i)?.removeFromSuperview();self?.refresh()},for:.touchUpInside)
                    v.addSubview(button)
                }
            }
        }
        guard config.vertical,!isZooming,pending==nil else{return}
        let visibleBreak=breakHosts.first(where:{$0.value.view.frame.minY < visible.maxY && $0.value.view.frame.maxY > visible.minY})
        let nextBreakIndex=visibleBreak?.key
        if nextBreakIndex != visibleBreakIndex {
            visibleBreakIndex=nextBreakIndex
            if let index=nextBreakIndex {DispatchQueue.main.async{[weak self] in self?.config.onBreak(index)}}
        }
        let (i,fraction)=location()
        if visibleBreak != nil {
            if let (index,host)=visibleBreak,visible.minY >= host.view.frame.minY {
                if lastPage != index {lastPage=index;DispatchQueue.main.async{[weak self] in self?.config.onPosition(index)}}
                if !atEnd {atEnd=true;DispatchQueue.main.async{[weak self] in self?.config.end(true)}}
                if Date.timeIntervalSinceReferenceDate-lastWrite>0.6 {save();DispatchQueue.main.async{[weak self] in self?.config.onAnchor(index,1)}}
                return
            }
        }
        if lastPage != i+1 {
            lastPage=i+1
            DispatchQueue.main.async{[weak self] in guard let self,!self.disposed,self.lastPage==i+1 else{return};self.config.onPosition(i+1)}
        }
        let bottom=visibleBreak != nil || (footer.map{$0.view.frame.minY<visible.maxY} ?? false)
        if bottom != atEnd {
            atEnd=bottom
            DispatchQueue.main.async{[weak self] in guard let self,!self.disposed else{return};self.config.end(bottom)}
        }
        if Date.timeIntervalSinceReferenceDate-lastWrite>0.6 {save();let p=i+1;DispatchQueue.main.async{[weak self] in self?.config.onAnchor(p,fraction)}}
    }
    private func save(){
        guard config.vertical,!frames.isEmpty,pending==nil else{return}
        let (i,f)=location()
        UserDefaults.standard.set([Double(i+1),Double(f)],forKey:config.key)
        lastWrite=Date.timeIntervalSinceReferenceDate
    }
    func dispose(){
        if config.vertical,!frames.isEmpty {let (i,f)=location();config.onAnchor(i+1,f)}
        save();disposed=true;timer?.invalidate();timer=nil;delegate=nil
        jobs.values.forEach{$0.cancel()};jobs.removeAll();views.removeAll()
        for host in Array(breakHosts.values)+[footer].compactMap({$0}) {host.willMove(toParent:nil);host.view.removeFromSuperview();host.removeFromParent()}
        footer=nil;breakHosts.removeAll()
    }
}
