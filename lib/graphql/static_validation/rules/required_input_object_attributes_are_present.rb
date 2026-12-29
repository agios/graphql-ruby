# frozen_string_literal: true
#--
# typed: strict
module GraphQL
  module StaticValidation
    #--
    # @requires_ancestor: GraphQL::StaticValidation::BaseVisitor
    # @requires_ancestor: GraphQL::StaticValidation::ArgumentsAreDefined
    module RequiredInputObjectAttributesArePresent
      #: (GraphQL::Language::Nodes::InputObject node, GraphQL::Language::Nodes::AbstractNode parent) -> void
      def on_input_object(node, parent)
        if parent.is_a? GraphQL::Language::Nodes::Argument
          validate_input_object(node, context, parent)
        end
        super
      end

      private

      # The type of the argument which the current input object literal was given to.
      # It's `nil` inside custom scalar literals (eg, JSON), because their keys don't have definitions.
      #: () -> GraphQL::Schema::Member::type_definition?
      def get_parent_type
        arg_defn = current_argument_definition
        arg_defn ? arg_defn.type.unwrap : nil
      end

      #: (GraphQL::Language::Nodes::InputObject ast_node, GraphQL::StaticValidation::ValidationContext context, GraphQL::Language::Nodes::Argument parent) -> void
      def validate_input_object(ast_node, context, parent)
        parent_type = get_parent_type
        return unless parent_type && parent_type.kind.input_object?

        required_fields = context.types.arguments(parent_type)
          .select{ |arg| arg.type.kind.non_null? && !arg.default_value? }
          .map!(&:graphql_name)

        present_fields = ast_node.arguments.map(&:name)
        missing_fields = required_fields - present_fields

        missing_fields.each do |missing_field|
          path = [*context.path, missing_field]
          missing_field_type = context.types.argument(parent_type, missing_field).type
          add_error(RequiredInputObjectAttributesArePresentError.new(
            "Argument '#{missing_field}' on InputObject '#{parent_type.to_type_signature}' is required. Expected type #{missing_field_type.to_type_signature}",
            argument_name: missing_field,
            argument_type: missing_field_type.to_type_signature,
            input_object_type: parent_type.to_type_signature,
            path: path,
            nodes: ast_node,
          ))
        end
      end
    end
  end
end
