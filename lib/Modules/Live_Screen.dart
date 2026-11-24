import 'package:conditional_builder_null_safety/conditional_builder_null_safety.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sportflix/Modle/CatageroyModle.dart';
import 'package:sportflix/Modules/Tv_Screen.dart';
import 'package:sportflix/shared/Cubit/cubit.dart';
import 'package:sportflix/shared/Cubit/stales.dart';
import 'package:sportflix/shared/components/components.dart';




class LiveScreen extends StatelessWidget {
  const LiveScreen({super.key});


  @override
  Widget build(BuildContext context) {

    return BlocConsumer<AppCubit, AppStates>(
      listener: (context, state) {
        // TODO: implement listener
      },
      builder: (context, state) {
        var modle=AppCubit.get(context);
        return ConditionalBuilder(
            condition: modle.catageroylist.isNotEmpty,
            builder: (context) => ListView.separated(
                physics: const BouncingScrollPhysics(),
                itemBuilder: (context, index) =>catagorybuild(modle: modle.catageroylist[index],context:context),

                separatorBuilder: (context, index) => const SizedBox(height: 20),
                itemCount: modle.catageroylist.length),
            fallback: (context) => const Center(child: CircularProgressIndicator()),
        );
      },
    );
  }

  Widget catagorybuild({required catageroymodle modle,required context})=>     InkWell(
    onTap: ()
    {
      navigatorto(context: context, widget: Tv_Screen(id: modle.doc!));
    },
    child: Card(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20.0),
          border: Border.all(color: Colors.red,),
          color: Colors.white,

        ),
        height: 50,
        width: double.infinity,

        child: Center(child: Text(modle.name)),
      ),
    ),
  );
}
