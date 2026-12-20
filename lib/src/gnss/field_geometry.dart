import 'dart:math' as math;
typedef GeoPoint = Map<String,double>;
bool validPoint(GeoPoint p) {
 final a=p['latitude'], b=p['longitude'];
 return a!=null && b!=null && a.isFinite && b.isFinite && a.abs()<=90 && b.abs()<=180;
}
List<List<double>> localPoints(List<GeoPoint> points) {
 if(points.isEmpty || !points.every(validPoint)) return [];
 final a=points.first['latitude']!, b=points.first['longitude']!;
 const k=111195.0;
 return points.map((p)=>[((p['longitude']!-b+540)%360-180)*k*math.cos(a*math.pi/180),(p['latitude']!-a)*k]).toList();
}
double polygonArea(List<GeoPoint> points) {
 final p=localPoints(points);
 if(p.length<3) return 0;
 double sum=0;
 for(int i=0;i<p.length;i++){final j=(i+1)%p.length;sum+=p[i][0]*p[j][1]-p[j][0]*p[i][1];}
 return sum.abs()/2;
}
String accuracyLabel(double a)=> !a.isFinite || a<0 ? 'Unavailable' : a<=2 ? 'Good phone fix' : a<=10 ? 'Approximate boundary' : 'Low accuracy';
double trackLength(List<GeoPoint> points){
 final p=localPoints(points);double d=0;
 for(int i=1;i<p.length;i++){final x=p[i][0]-p[i-1][0],y=p[i][1]-p[i-1][1];d+=math.sqrt(x*x+y*y);}
 return d;
}
