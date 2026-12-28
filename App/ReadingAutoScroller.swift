import SwiftUI
import UIKit

struct ReadingAutoScroller:UIViewRepresentable{
    let enabled:Bool
    let speed:Double
    func makeCoordinator()->Coordinator{Coordinator()}
    func makeUIView(context:Context)->UIView{
        let v=UIView(frame:.zero);v.isUserInteractionEnabled=false
        context.coordinator.view=v;return v
    }
    func updateUIView(_ uiView:UIView,context:Context){
        context.coordinator.speed=speed
        if enabled{context.coordinator.start()}else{context.coordinator.stop()}
    }
    static func dismantleUIView(_ uiView:UIView,coordinator:Coordinator){coordinator.stop()}
    final class Coordinator{
        weak var view:UIView?
        var speed=3.0
        var timer:Timer?
        func start(){
            guard timer==nil else{return}
            timer=Timer.scheduledTimer(withTimeInterval:1.0/30,repeats:true){[weak self] _ in self?.tick()}
        }
        func stop(){timer?.invalidate();timer=nil}
        private func tick(){
            var parent=view?.superview
            while let current=parent,!(current is UIScrollView){parent=current.superview}
            guard let scroll=parent as? UIScrollView,!scroll.isDragging,!scroll.isDecelerating else{return}
            let maxY=max(-scroll.adjustedContentInset.top,scroll.contentSize.height-scroll.bounds.height+scroll.adjustedContentInset.bottom)
            guard scroll.contentOffset.y<maxY else{return}
            scroll.contentOffset.y=min(maxY,scroll.contentOffset.y+CGFloat(10+speed*12)/30)
        }
        deinit{stop()}
    }
}
