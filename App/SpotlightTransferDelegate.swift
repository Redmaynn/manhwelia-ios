import Foundation

final class SpotlightTransferDelegate:NSObject,URLSessionTaskDelegate {
    let progress:(Double)->Void
    init(progress:@escaping(Double)->Void){self.progress=progress}
    func urlSession(_ session:URLSession,task:URLSessionTask,didSendBodyData bytesSent:Int64,totalBytesSent:Int64,totalBytesExpectedToSend:Int64){
        guard totalBytesExpectedToSend>0 else{return}
        progress(min(1,Double(totalBytesSent)/Double(totalBytesExpectedToSend)))
    }
}
