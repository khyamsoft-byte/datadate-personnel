import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import '../../../../core/widgets/app_page.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../data/local/app_database.dart';
class EmployeeNoticesPage extends StatelessWidget{
 const EmployeeNoticesPage({super.key,required this.employeeId});final String employeeId;
 @override Widget build(BuildContext context){
  final db=context.watch<AppDatabase>();final e=db.employeeById(employeeId);
  if(e==null)return PageScaffold(title:'اعلان‌های پرسنل',showBackButton:true,child:EmptyState(title:'پرسنل یافت نشد'));
  final notices=db.noticesFor(employeeId);final unread=notices.where((n)=>!n.read).length;
  return PageScaffold(title:'اعلان‌های پرسنل',subtitle:e.fullName,showBackButton:true,child:AppCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   SectionHeader(title:'اعلان‌های آفلاین',subtitle:'$unread خوانده‌نشده'),
   if(notices.isEmpty)EmptyState(title:'اعلانی وجود ندارد'),
   for(final n in notices)Material(color:Colors.transparent,child:ListTile(contentPadding:EdgeInsets.zero,leading:HugeIcon(icon: n.read?HugeIcons.strokeRoundedNotification01:HugeIcons.strokeRoundedNotification01),title:Text(n.title),subtitle:Text('${n.message}\n${n.createdAt.toString().split('.').first}'),trailing:n.read?const HugeIcon(icon: HugeIcons.strokeRoundedHome01,color:Colors.green):TextButton(onPressed:()=>db.markEmployeeNoticeRead(n.id),child:const Text('خواندم')))),
  ])));
 }
}