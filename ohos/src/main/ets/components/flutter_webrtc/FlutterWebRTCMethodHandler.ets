import { Log } from '@ohos/flutter_ohos';
import type { MethodCall, MethodCallHandler, MethodResult } from '@ohos/flutter_ohos';
import type { WebRTCEngine } from './engine/WebRTCEngine';
const TAG = 'FlutterWebRTCMethodHandler';
export default class FlutterWebRTCMethodHandler implements MethodCallHandler {
    private engine: WebRTCEngine;
    constructor(engine: WebRTCEngine) {
        this.engine = engine;
    }
    onMethodCall(call: MethodCall, result: MethodResult): void {
        Log.i(TAG, `onMethodCall: ${call.method}`);
        if (!this.engine.handle(call, result)) {
            result.notImplemented();
        }
    }
}
