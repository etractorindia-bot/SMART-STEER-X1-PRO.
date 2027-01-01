import 'field_geometry.dart';

String? gpsRejection(GeoPoint p, double accuracy, Duration age) {
  if (!validPoint(p)) return 'Invalid coordinates';
  if (!accuracy.isFinite || accuracy < 0) return 'Invalid accuracy';
  if (age.isNegative) return 'Future GPS fix';
  if (age > const Duration(seconds: 10)) return 'Stale GPS fix';
  if (accuracy > 10) return 'Accuracy exceeds 10 m';
  return null;
}

String? boundaryError(List<GeoPoint> points) {
  if (points.length < 3 || points.length > 500) return 'Requires 3–500 points';
  if (!points.every(validPoint)) return 'Invalid coordinates';
  final p = localPoints(points);
  double cross(List<double> a,List<double> b,List<double> c) =>
    (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);
  bool on(List<double> a,List<double> b,List<double> c) =>
    cross(a,b,c).abs()<1e-8 &&
    (c[0]-a[0])*(c[0]-b[0])<=0 &&
    (c[1]-a[1])*(c[1]-b[1])<=0;
  for(var i=0;i<p.length;i++){
    for(var j=i+1;j<p.length;j++){
      if(trackLength([points[i],points[j]])<0.1) return 'Duplicate points';
      final k=(i+1)%p.length,l=(j+1)%p.length;
      if(k==j || l==i) continue;
      final a=p[i],b=p[k],c=p[j],d=p[l];
      if(on(a,b,c)||on(a,b,d)||on(c,d,a)||on(c,d,b)||
        (cross(a,b,c)*cross(a,b,d)<0 && cross(c,d,a)*cross(c,d,b)<0)) {
        return 'Self-intersecting boundary';
      }
    }
  }
  if(polygonArea(points)<1) return 'Area below 1 m²';
  return null;
}
