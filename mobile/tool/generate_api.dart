import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

typedef Json = Map<String, dynamic>;

void main() {
  final file = File('../shared/openapi/our-money.yaml');
  final spec =
      jsonDecode(jsonEncode(loadYaml(file.readAsStringSync()))) as Json;
  File('lib/api/client.g.dart')
      .writeAsStringSync(ApiGenerator(spec).generate());
}

class ApiGenerator {
  ApiGenerator(this.spec) : schemas = spec['components']['schemas'] as Json {
    for (final entry in schemas.entries) {
      final mapping =
          (entry.value as Json)['discriminator']?['mapping'] as Json?;
      if (mapping == null) continue;
      for (final variant in mapping.entries) {
        variants[refName(variant.value as String)] = (entry.key, variant.key);
      }
    }
  }

  final Json spec;
  final Json schemas;
  final variants = <String, (String, String)>{};
  final enums = <String, List<String>>{};

  String generate() {
    final models = [
      for (final entry in schemas.entries)
        model(entry.key, entry.value as Json),
    ];
    final operations = <String>[];
    for (final entry in (spec['paths'] as Json).entries) {
      final path = entry.value as Json;
      for (final method in path.entries.where(
        (entry) => entry.key != 'parameters',
      )) {
        operations.add(
          operation(entry.key, method.key, method.value as Json, path),
        );
      }
    }
    return [
      '// Generated from shared/openapi/our-money.yaml by tool/generate_api.dart.',
      "import 'package:dio/dio.dart';",
      '''
typedef ApiJson = Map<String, Object?>;

/// An explicitly supplied nullable field in an update request.
class NullableField<T> {
  const NullableField(this.value);
  final T? value;
}
''',
      ...enums.entries.map((entry) => enumSource(entry.key, entry.value)),
      ...models,
      '''
/// Uses the caller's Dio configuration for its base URL, credentials and timeouts.
class OurMoneyApi {
  OurMoneyApi(this._dio);

  final Dio _dio;

  ${operations.join('\n\n')}
}
''',
    ].join('\n\n');
  }

  String enumSource(String name, List<String> values) =>
      '''
enum $name {
  ${values.map((value) => "${identifier(value)}('$value')").join(', ')};

  const $name(this.wireValue);
  final String wireValue;

  static $name fromJson(Object? value) =>
      values.firstWhere((member) => member.wireValue == value);
}
''';

  String model(String name, Json schema) {
    if (schema['oneOf'] != null) return union(name, schema);
    if (schema['type'] is String && schema['type'] != 'object') {
      if (schema['enum'] != null) {
        enums[name] = (schema['enum'] as List).whereType<String>().toList();
        return '';
      }
      return 'typedef $name = ${type(schema, name)};';
    }
    final (properties, required, unionName) = fields(schema);
    final variant = variants[name];
    final members = [
      for (final entry in properties.entries)
        if (variant == null || entry.key != 'entity')
          Field(
            name: entry.key,
            schema: entry.value as Json,
            required: required.contains(entry.key),
            distinguishNull: name.startsWith('Update'),
          ),
    ];
    final constructor = [
      if (unionName != null) 'required this.change,',
      for (final field in members)
        "${field.required ? 'required ' : ''}this.${field.name},",
    ].join('\n');
    final declarations = [
      if (variant != null) "@override\nString get entity => '${variant.$2}';",
      if (unionName != null) 'final $unionName change;',
      for (final field in members)
        'final ${fieldType(name, field)} ${field.name};',
    ].join('\n');
    final decodeFields = [
      if (unionName != null) 'change: $unionName.fromJson(json),',
      for (final field in members)
        '${field.name}: ${decodeField(name, field)},',
    ].join('\n');
    final encoded = [
      if (variant != null) "'entity': entity,",
      if (unionName != null) '...change.toJson(forRequest: forRequest),',
      for (final field in members) encodeField(name, field),
    ].join('\n');
    final inherits = variant == null ? '' : ' extends ${variant.$1}';
    return '''
final class $name$inherits {
  const $name({$constructor});

  $declarations

  factory $name.fromJson(ApiJson json) => $name($decodeFields);

  ${variant == null ? '' : '@override'}
  ApiJson toJson({bool forRequest = false}) => {$encoded};
}
''';
  }

  String union(String name, Json schema) {
    final discriminator = schema['discriminator'] as Json;
    final mapping = discriminator['mapping'] as Json;
    final property = discriminator['propertyName'] as String;
    final cases = [
      for (final entry in mapping.entries)
        "'${entry.key}' => ${refName(entry.value as String)}.fromJson(json),",
    ].join('\n');
    return '''
sealed class $name {
  const $name();

  String get $property;
  ApiJson toJson({bool forRequest = false});

  factory $name.fromJson(ApiJson json) => switch (json['$property']) {
    $cases
    _ => throw FormatException('Unknown $property', json['$property']),
  };
}
''';
  }

  (Json, Set<String>, String?) fields(Json schema) {
    final properties = <String, dynamic>{...?schema['properties'] as Json?};
    final required = {...?((schema['required'] as List?)?.cast<String>())};
    String? unionName;
    for (final component in (schema['allOf'] as List?) ?? []) {
      final resolved = resolve(component as Json);
      if (resolved['oneOf'] != null) {
        unionName = refName(component[r'$ref'] as String);
        continue;
      }
      final (nested, mandatory, nestedUnion) = fields(resolved);
      properties.addAll(nested);
      required.addAll(mandatory);
      unionName ??= nestedUnion;
    }
    return (properties, required, unionName);
  }

  Json resolve(Json node) {
    final ref = node[r'$ref'] as String?;
    if (ref == null) return node;
    return ref
        .split('/')
        .skip(1)
        .fold(spec, (Json current, key) => current[key] as Json);
  }

  String fieldType(String model, Field field) {
    final base = type(field.schema, '$model${upper(field.name)}');
    if (field.explicitNull) return 'NullableField<$base>?';
    return '$base${field.nullable ? '?' : ''}';
  }

  String decodeField(String model, Field field) {
    final key = "json['${field.name}']";
    final decoded = decode(field.schema, '$model${upper(field.name)}', key);
    if (field.explicitNull) {
      return "json.containsKey('${field.name}') ? NullableField($key == null ? null : $decoded) : null";
    }
    return field.nullable ? '$key == null ? null : $decoded' : decoded;
  }

  String encodeField(String model, Field field) {
    final value = field.name;
    final conditions = [
      if (field.schema['readOnly'] == true) '!forRequest',
      if (field.explicitNull) '$value != null',
    ];
    final condition = conditions.isEmpty
        ? ''
        : "if (${conditions.join(' && ')}) ";
    final source = field.explicitNull ? '$value!.value' : value;
    final encoded = encode(
      field.schema,
      '$model${upper(value)}',
      source,
      nullable: field.nullable,
    );
    final omitNull = !field.required && !field.explicitNull ? '?' : '';
    return "$condition'$value': $omitNull$encoded,";
  }

  String type(Json schema, String name) {
    final ref = schema[r'$ref'] as String?;
    if (ref != null) return refName(ref);
    if (schema['allOf'] case [final Json component]) {
      return type(component, name);
    }
    if (schema['enum'] case final List values) {
      enums[name] = values.whereType<String>().toList();
      return name;
    }
    return switch (schema['type']) {
      'string' => 'String',
      'integer' => 'int',
      'boolean' => 'bool',
      'number' => 'num',
      'array' => 'List<${type(schema['items'] as Json, '${name}Item')}>',
      'object' when schema['additionalProperties'] is Json =>
        'Map<String, ${type(schema['additionalProperties'] as Json, '${name}Value')}>',
      'object' => 'ApiJson',
      _ => throw FormatException('Unsupported schema for $name', schema),
    };
  }

  String decode(Json schema, String name, String source) {
    final ref = schema[r'$ref'] as String?;
    if (ref != null) {
      final referredName = refName(ref);
      final target = resolve(schema);
      if (target['enum'] != null) return '$referredName.fromJson($source)';
      if (target['oneOf'] != null ||
          target['allOf'] != null ||
          target['type'] == 'object') {
        return '$referredName.fromJson($source as ApiJson)';
      }
      return decode(target, referredName, source);
    }
    if (schema['allOf'] case [final Json component]) {
      return decode(component, name, source);
    }
    if (schema['enum'] != null) {
      return '${type(schema, name)}.fromJson($source)';
    }
    if (schema['type'] == 'array') {
      final item = decode(schema['items'] as Json, '${name}Item', 'item');
      return '($source as List).map((item) => $item).toList()';
    }
    if (schema['additionalProperties'] case final Json value) {
      final item = decode(value, '${name}Value', 'value');
      return '($source as ApiJson).map((key, value) => MapEntry(key, $item))';
    }
    return '$source as ${type(schema, name)}';
  }

  String encode(
    Json schema,
    String name,
    String source, {
    bool nullable = false,
    String requestFlag = 'forRequest',
  }) {
    final access = nullable ? '?.' : '.';
    final ref = schema[r'$ref'] as String?;
    if (ref != null) {
      final target = resolve(schema);
      if (target['oneOf'] != null ||
          target['allOf'] != null ||
          target['properties'] != null) {
        return '$source${access}toJson(forRequest: $requestFlag)';
      }
      return encode(
        target,
        refName(ref),
        source,
        nullable: nullable,
        requestFlag: requestFlag,
      );
    }
    if (schema['allOf'] case [final Json part]) {
      return encode(
        part,
        name,
        source,
        nullable: nullable,
        requestFlag: requestFlag,
      );
    }
    if (schema['enum'] != null) return '$source${access}wireValue';
    if (schema['type'] == 'array') {
      final item = encode(
        schema['items'] as Json,
        '${name}Item',
        'item',
        requestFlag: requestFlag,
      );
      return item == 'item'
          ? source
          : '$source${access}map((item) => $item).toList()';
    }
    return source;
  }

  String operation(String path, String method, Json operation, Json pathItem) {
    final name = operation['operationId'] as String;
    final parameters = [
      for (final param in [
        ...?pathItem['parameters'] as List?,
        ...?operation['parameters'] as List?,
      ])
        resolve(param as Json),
    ];
    final args = <String>[];
    final headers = <String>[];
    final query = <String>[];
    for (final param in parameters) {
      final wire = param['name'] as String;
      final arg = identifier(wire);
      final required = param['required'] == true;
      final schema = param['schema'] as Json;
      final symbol = '${upper(name)}${upper(arg)}';
      args.add(
        "${required ? 'required ' : ''}${type(schema, symbol)}${required ? '' : '?'} $arg,",
      );
      if (param['in'] == 'path') {
        path = path.replaceAll('{$wire}', '\${Uri.encodeComponent($arg)}');
      } else {
        final value = encode(schema, symbol, arg, nullable: !required);
        final entry = "'$wire': ${required ? '' : '?'}$value,";
        (param['in'] == 'header' ? headers : query).add(entry);
      }
    }
    final body =
        operation['requestBody']?['content']?['application/json']?['schema']
            as Json?;
    if (body != null) {
      args.add('required ${type(body, '${upper(name)}Body')} body,');
    }
    final success = (operation['responses'] as Json).entries.firstWhere(
      (entry) => entry.key.startsWith('2'),
    );
    final content = resolve(success.value as Json)['content'] as Json?;
    final plain = content?.containsKey('text/plain') == true;
    final response = content?.values.single['schema'] as Json?;
    final result = response == null
        ? 'void'
        : type(response, '${upper(name)}Result');
    final data = body == null
        ? ''
        : "data: ${encode(body, '${upper(name)}Body', 'body', requestFlag: 'true')},";
    final responseType = plain ? 'responseType: ResponseType.plain,' : '';
    final queryArg = query.isEmpty
        ? ''
        : "queryParameters: {${query.join('\n')}},";
    final headersArg = headers.isEmpty
        ? ''
        : "headers: {${headers.join('\n')}},";
    final signature = args.isEmpty ? '()' : "({${args.join('\n')}})";
    final awaitResult = response == null ? 'await' : 'final response = await';
    final decodeResult = response == null
        ? ''
        : "return ${decode(response, '${upper(name)}Result', 'response.data')};";
    return '''
Future<$result> $name$signature async {
  $awaitResult _dio.request<Object?>(
    '$path',
    $data
    $queryArg
    options: Options(method: '${method.toUpperCase()}', $headersArg $responseType),
  );
  $decodeResult
}
''';
  }
}

class Field {
  const Field({
    required this.name,
    required this.schema,
    required this.required,
    required this.distinguishNull,
  });

  final String name;
  final Json schema;
  final bool required;
  final bool distinguishNull;

  bool get nullable => !required || schema['nullable'] == true;
  bool get explicitNull =>
      distinguishNull && !required && schema['nullable'] == true;
}

String refName(String ref) => ref.split('/').last;
String upper(String value) => value[0].toUpperCase() + value.substring(1);
String identifier(String value) {
  final [first, ...rest] = value.split(RegExp('[-_]'));
  return first[0].toLowerCase() + first.substring(1) + rest.map(upper).join();
}
