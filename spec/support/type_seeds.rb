# frozen_string_literal: true

require 'rbs'

# The type seeds of an RBS file (spinel/sig, plan 54) held against real objects: Spinel trusts a seed about the values
# it can't see, and ignores one that names nothing. Only the instance variables are checked, not the method signatures, and only
# the types the seeds use: classes, `bool`, lists of either and any of them or nil.
class TypeSeeds
  # The checks of a value against each kind of RBS type.
  HOLDS = {
    RBS::Types::Bases::Bool => ->(_type, value) { [true, false].include?(value) },
    RBS::Types::Optional => ->(type, value) { value.nil? || TypeSeeds.holds?(type.type, value) },
    RBS::Types::ClassInstance => ->(type, value) do
      value.is_a?(Object.const_get(type.name.to_s)) &&
        type.args.all? { |element_type| value.all? { |element| TypeSeeds.holds?(element_type, element) } }
    end
  }.freeze

  def self.holds?(type, value) = HOLDS.fetch(type.class).call(type, value)

  def initialize(source)
    _buffer, _directives, declarations = RBS::Parser.parse_signature(source)
    @types_by_class = {}
    collect(declarations, [])
  end

  # What the seeds say that isn't so of `root` and the objects of this project behind it, one sentence each.
  def mismatches(root)
    objects_by_class = reachable_from(root).group_by { |object| object.class.name }
    @types_by_class.flat_map do |class_name, types|
      objects = objects_by_class[class_name]
      next ["#{class_name} is not reached"] unless objects

      objects.flat_map { |object| mismatches_of(object, class_name, types) }.uniq
    end
  end

  private

  def collect(declarations, namespace)
    declarations.each do |declaration|
      path = [*namespace, declaration.name.to_s]
      nested, members = declaration.members.partition { |member| member.is_a?(RBS::AST::Declarations::Base) }
      variables = members.grep(RBS::AST::Members::InstanceVariable)
      add(path.join('::'), variables) if variables.any?
      collect(nested, path)
    end
  end

  # A class may be opened more than once: each block adds to the ones before it.
  def add(class_name, variables)
    types = variables.to_h { |variable| [variable.name, variable.type] }
    @types_by_class[class_name] = @types_by_class.fetch(class_name, {}).merge(types)
  end

  def mismatches_of(object, class_name, types)
    types.filter_map do |name, type|
      next "#{class_name} has no #{name}" unless object.instance_variable_defined?(name)

      value = object.instance_variable_get(name)
      "#{class_name} #{name}: #{type} holds #{value.inspect}" unless self.class.holds?(type, value)
    end
  end

  def reachable_from(root)
    reached = {}.compare_by_identity
    pending = [root]
    until pending.empty?
      object = pending.pop
      next if reached.has_key?(object) || !object.class.name.to_s.start_with?('Ruby::Nes')

      reached[object] = true
      pending.concat(object.instance_variables.flat_map { |name| object.instance_variable_get(name) })
    end
    reached.keys
  end
end
