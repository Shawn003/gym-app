import 'dart:convert';
import 'dart:io';

import 'package:gym_tracker/features/exercises/domain/dataset_exercise.dart';

/// The bundled free-exercise-db dataset, read straight from the asset file.
List<DatasetExercise> loadBundledDataset() =>
    (jsonDecode(File('assets/exercise_db/exercises.json').readAsStringSync())
            as List)
        .map((e) => DatasetExercise.fromJson(e as Map<String, dynamic>))
        .toList();
