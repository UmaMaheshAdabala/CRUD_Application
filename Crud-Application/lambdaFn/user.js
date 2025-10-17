const { DynamoDBClient } = require("@aws-sdk/client-dynamodb");
const {
  DynamoDBDocumentClient,
  ScanCommand,
  PutCommand,
  GetCommand,
  UpdateCommand,
  DeleteCommand,
} = require("@aws-sdk/lib-dynamodb");
const { v4: uuidv4 } = require("uuid");

// DynamoDB setup
const dbClient = new DynamoDBClient({ region: "ap-south-1" });
const docClient = DynamoDBDocumentClient.from(dbClient);
const TABLE_NAME = "userDB";

exports.handler = async (event) => {
  console.log("Event Received:", JSON.stringify(event, null, 2));

  try {
    const method = event.httpMethod || event.requestContext?.http?.method;
    let body = {};

    if (event.body) {
      try {
        body = JSON.parse(event.body);
      } catch {
        console.error("Invalid JSON format :", event.body);
        return {
          statusCode: 400,
          body: JSON.stringify({ message: "Invalid JSON format" }),
        };
      }
    }

    console.log(`HTTP Method: ${method}`);

    switch (method) {
      // POST
      case "POST": {
        console.log("Create user request:", body);

        if (!body.name || !body.email) {
          console.warn("Missing required fields (name or email)");
          return {
            statusCode: 400,
            body: JSON.stringify({ message: "Missing name or email" }),
          };
        }

        const id = uuidv4();
        await docClient.send(
          new PutCommand({
            TableName: TABLE_NAME,
            Item: { id, name: body.name, email: body.email },
          })
        );

        console.log(`User created successfully with ID: ${id}`);

        return {
          statusCode: 200,
          body: JSON.stringify({
            message: "User created",
            data: { id, ...body },
          }),
        };
      }

      // GET
      case "GET": {
        console.log(" GET request received");

        if (event.pathParameters && event.pathParameters.id) {
          console.log("Fetching user by ID:", event.pathParameters.id);
          const data = await docClient.send(
            new GetCommand({
              TableName: TABLE_NAME,
              Key: { id: event.pathParameters.id },
            })
          );

          if (!data.Item) {
            console.warn(` User not found: ${event.pathParameters.id}`);
            return {
              statusCode: 400,
              body: JSON.stringify({ message: "User not found" }),
            };
          }

          console.log(` User fetched: ${JSON.stringify(data.Item)}`);
          return {
            statusCode: 200,
            body: JSON.stringify({ message: "User fetched", data: data.Item }),
          };
        }

        console.log("Fetching all users...");
        const data = await docClient.send(
          new ScanCommand({ TableName: TABLE_NAME })
        );

        console.log(`${data.Items?.length || 0} users fetched`);
        return {
          statusCode: 200,
          body: JSON.stringify({
            message: "Users fetched",
            data: data.Items || [],
          }),
        };
      }

      // UPDATE
      case "PUT": {
        console.log(" Update user request:", body);

        if (!body.id || !body.name || !body.email) {
          console.warn("id, name, and email required");
          return {
            statusCode: 400,
            body: JSON.stringify({ message: "id, name, and email required" }),
          };
        }

        await docClient.send(
          new UpdateCommand({
            TableName: TABLE_NAME,
            Key: { id: body.id },
            UpdateExpression: "SET #n = :n, email = :e",
            ExpressionAttributeNames: { "#n": "name" },
            ExpressionAttributeValues: { ":n": body.name, ":e": body.email },
          })
        );

        console.log(`User ${body.id} updated successfully`);
        return {
          statusCode: 200,
          body: JSON.stringify({ message: `User ${body.id} updated` }),
        };
      }

      // DELETE
      case "DELETE": {
        console.log("Delete user request:", body);

        const id = body.id || (event.pathParameters && event.pathParameters.id);
        if (!id) {
          console.warn(" Missing user ID for delete");
          return {
            statusCode: 400,
            body: JSON.stringify({ message: "id required for delete" }),
          };
        }

        await docClient.send(
          new DeleteCommand({ TableName: TABLE_NAME, Key: { id } })
        );

        console.log(`User ${id} deleted successfully`);
        return {
          statusCode: 200,
          body: JSON.stringify({ message: `User ${id} deleted` }),
        };
      }

      default:
        console.error(" Unsupported method:", method);
        return {
          statusCode: 400,
          body: JSON.stringify({ message: "Unsupported method" }),
        };
    }
  } catch (err) {
    console.error(" Internal Server Error:", err);
    return {
      statusCode: 500,
      body: JSON.stringify({
        message: "Internal Server-Error",
        error: err.message,
      }),
    };
  }
};
