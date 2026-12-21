import { DataTypes, Model, Optional } from 'sequelize';
import { sequelize } from '../config/database';

interface InviteAttributes {
  id: number;
  team_id: number;
  email: string;
  role: 'athlete' | 'coach';
  token: string;
  expires_at: Date;
  used_at: Date | null;
  created_by: number;
  created_at?: Date;
}

type InviteCreationAttributes = Optional<InviteAttributes, 'id' | 'created_at' | 'used_at'>;

// Convite de uso único para entrar numa equipa, enviado por email pelo Admin.
// O token só serve para o email convidado e expira ao fim de 7 dias.
export class Invite extends Model<InviteAttributes, InviteCreationAttributes> implements InviteAttributes {
  public id!: number;
  public team_id!: number;
  public email!: string;
  public role!: 'athlete' | 'coach';
  public token!: string;
  public expires_at!: Date;
  public used_at!: Date | null;
  public created_by!: number;
  public readonly created_at!: Date;
}

Invite.init(
  {
    id: { type: DataTypes.INTEGER, autoIncrement: true, primaryKey: true },
    team_id: { type: DataTypes.INTEGER, allowNull: false },
    email: { type: DataTypes.STRING(255), allowNull: false },
    role: { type: DataTypes.ENUM('athlete', 'coach'), allowNull: false },
    token: { type: DataTypes.STRING(64), allowNull: false, unique: true },
    expires_at: { type: DataTypes.DATE, allowNull: false },
    used_at: { type: DataTypes.DATE, allowNull: true },
    created_by: { type: DataTypes.INTEGER, allowNull: false },
    created_at: { type: DataTypes.DATE, defaultValue: DataTypes.NOW },
  },
  { sequelize, tableName: 'invites', timestamps: false }
);
