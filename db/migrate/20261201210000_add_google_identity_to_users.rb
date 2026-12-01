class AddGoogleIdentityToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :provider, :string
    add_column :users, :uid, :string
    add_column :users, :email, :string
    add_index :users, [ :provider, :uid ], unique: true
    add_index :users, :email, unique: true, where: "email IS NOT NULL"
  end
end
