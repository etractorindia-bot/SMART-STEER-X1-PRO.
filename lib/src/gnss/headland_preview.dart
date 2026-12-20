import 'dart:math' as math;
/// Rectangular geometric preview only; no executable vehicle path.
List<List<double>> headlandRings(double width,double length,double headland,double implement) {
 if (![width,length,headland,implement].every((v)=>v.isFinite && v>0) || headland*2>=math.min(width,length) || headland/implement>500) return [];
 final count=(headland/implement).ceil();
 return List.generate(count,(i){
 final inset=(i+0.5)*headland/count;
 return [inset,inset,width-inset,length-inset];
 });
}
double nominalHeadlandArea(double width,double length,double headland) {
 if (![width,length,headland].every((v)=>v.isFinite && v>0) || headland*2>=math.min(width,length)) return 0;
 return width*length-(width-2*headland)*(length-2*headland);
}
