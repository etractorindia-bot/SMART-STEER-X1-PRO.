import 'dart:math';

import 'package:flutter/material.dart';

import '../gnss/field_geometry.dart';

class LocalSketch extends CustomPainter {
 final List<GeoPoint> boundary,track;
 final GeoPoint? current;
 final bool validBoundary;
 final Set<int> starts;
 LocalSketch(this.boundary,this.track,this.current,this.validBoundary,this.starts);
 @override
 void paint(Canvas canvas,Size size){
 final all=localPoints([...boundary,...track,if(current!=null)current!]);
 if(all.isEmpty || size.width<20 || size.height<20)return;
 final xs=all.map((p)=>p[0]),ys=all.map((p)=>p[1]);
 final minX=xs.reduce(min),maxX=xs.reduce(max),minY=ys.reduce(min),maxY=ys.reduce(max);
 final a=current?['accuracy'] ?? 0.0;
 final radius=a.isFinite && a>0 ? a : 0.0;
 final spanX=max(20.0,maxX-minX+2*radius);
 final spanY=max(20.0,maxY-minY+2*radius);
 final scale=min((size.width-20)/spanX,(size.height-20)/spanY);
 Offset point(int i)=>Offset(size.width/2+(all[i][0]-(minX+maxX)/2)*scale,size.height/2-(all[i][1]-(minY+maxY)/2)*scale);
 void line(int start,int count,Color color,bool close){
 if(count==0)return;
 final path=Path()..moveTo(point(start).dx,point(start).dy);
 for(int i=start+1;i<start+count;i++){
   final p=point(i);
   if (!close && starts.contains(i-start)) {
     path.moveTo(p.dx,p.dy);
   } else {
     path.lineTo(p.dx,p.dy);
   }
 }
 if(close && count>=3) {
   path.close();
   if (validBoundary) {
     canvas.drawPath(path, Paint()..color = color.withAlpha(28));
   }
 }
 canvas.drawPath(path,Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=2);
 }
 line(0,boundary.length,Colors.amber,true);
 line(boundary.length,track.length,Colors.lightGreen,false);
 final marker = Paint()..color = Colors.lightGreen;
 final end = Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2;
 for (var i = 0; i < track.length; i++) {
   final p = point(boundary.length + i);
   if (starts.contains(i)) canvas.drawCircle(p, 4, marker);
   if (i == track.length - 1 || starts.contains(i+1)) {
     canvas.drawRect(Rect.fromCenter(center: p, width: 10, height: 10), end);
   }
 }
 for (var i = 0; i < boundary.length; i++) {
   canvas.drawCircle(point(i), i == 0 ? 5 : 3, Paint()..color = Colors.amber);
 }
 if(current!=null){
 final accuracy=current!['accuracy'];
 if(accuracy!=null && accuracy.isFinite && accuracy>0){
 canvas.drawCircle(point(all.length-1),accuracy*scale,Paint()..color=Colors.cyan.withAlpha(45));
 }
 canvas.drawCircle(point(all.length-1),5,Paint()..color=Colors.cyan);
 }
 final ruler= min(80.0,size.width-20);
 canvas.drawLine(Offset(10,size.height-5),Offset(10+ruler,size.height-5),Paint()..color=Colors.white70..strokeWidth=2);
 final label=TextPainter(text:TextSpan(text:'${(ruler/scale).toStringAsFixed(1)} m',style:const TextStyle(color:Colors.white70,fontSize:11)),textDirection:TextDirection.ltr)..layout();
 label.paint(canvas,Offset(10,size.height-20));
 }
 @override
 bool shouldRepaint(covariant LocalSketch oldDelegate) =>
     !identical(boundary, oldDelegate.boundary) ||
     !identical(track, oldDelegate.track) ||
     !identical(starts, oldDelegate.starts) ||
     current != oldDelegate.current || validBoundary != oldDelegate.validBoundary;
}
