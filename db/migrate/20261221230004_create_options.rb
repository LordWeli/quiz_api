class CreateOptions < ActiveRecord::Migration[8.1]
  def change
    create_table :options do |t|
      t.references :question, null: false, foreign_key: true
      t.string :body, null: false
      t.boolean :correct, null: false, default: false

      t.timestamps

      t.index :question_id, unique: true, where: "correct = true",
        name: "index_options_on_question_id_when_correct"
    end
  end
end
