import 'package:flutter/services.dart';

import 'package:webrtc_interface/webrtc_interface.dart';

import 'media_stream_track_impl.dart';
import 'utils.dart';

class RTCRtpReceiverNative extends RTCRtpReceiver {
  RTCRtpReceiverNative(
      this._id, this._track, this._parameters, this._peerConnectionId);

  factory RTCRtpReceiverNative.fromMap(Map<dynamic, dynamic> map,
      {required String peerConnectionId}) {
    // Support both standard keys (receiverId/track/rtpParameters)
    // and OHOS format (id/trackId/kind).
    final receiverId = map['receiverId'] ?? map['id'];

    final trackData = map['track'];
    final trackMap = (trackData is Map)
        ? trackData
        : (map['trackId'] != null
            ? <dynamic, dynamic>{
                'id': map['trackId'],
                'label': map['trackId'],
                'kind': map['kind'] ?? 'video',
                'enabled': true,
              }
            : <dynamic, dynamic>{
                'id': '',
                'label': '',
                'kind': 'audio',
                'enabled': true,
              });

    final rtpParamsData = map['rtpParameters'];
    final parameters = (rtpParamsData is Map)
        ? RTCRtpParameters.fromMap(rtpParamsData)
        : RTCRtpParameters();

    return RTCRtpReceiverNative(
        receiverId,
        MediaStreamTrackNative.fromMap(trackMap, peerConnectionId),
        parameters,
        peerConnectionId);
  }

  static List<RTCRtpReceiverNative> fromMaps(List<dynamic> map,
      {required String peerConnectionId}) {
    return map
        .map((e) =>
            RTCRtpReceiverNative.fromMap(e, peerConnectionId: peerConnectionId))
        .toList();
  }

  @override
  Future<List<StatsReport>> getStats() async {
    try {
      final response = await WebRTC.invokeMethod('getStats', <String, dynamic>{
        'peerConnectionId': _peerConnectionId,
        'trackId': track.id
      });
      var stats = <StatsReport>[];
      if (response != null) {
        List<dynamic> reports = response['stats'];
        for (var report in reports) {
          stats.add(StatsReport(report['id'], report['type'],
              report['timestamp'], report['values']));
        }
      }
      return stats;
    } on PlatformException catch (e) {
      throw 'Unable to RTCRtpReceiverNative::getStats: ${e.message}';
    }
  }

  /// private:
  String _id;
  String _peerConnectionId;
  MediaStreamTrack _track;
  RTCRtpParameters _parameters;

  /// The WebRTC specification only defines RTCRtpParameters in terms of senders,
  /// but this API also applies them to receivers, similar to ORTC:
  /// http://ortc.org/wp-content/uploads/2016/03/ortc.html#rtcrtpparameters*.
  @override
  RTCRtpParameters get parameters => _parameters;

  @override
  MediaStreamTrack get track => _track;

  @override
  String get receiverId => _id;

  String get peerConnectionId => _peerConnectionId;
}
