
-- PREDICTIVE FACE LOCK V3
-- F maintenu = tracking predictif
-- Y = activer / desactiver le tracking
-- Mode fixe : NEUTRAL (74 ms)
-- Rotation predictive : 180 degres maximum

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local player = Players.LocalPlayer

-- Nettoyage si le script est execute plusieurs fois
local ENV = getgenv()

if ENV.PredictiveFaceLockV3 then
    pcall(function()
        ENV.PredictiveFaceLockV3.Destroy()
    end)
end

local CONFIG = {
    NeutralMs = 74,
    MaxAngle = 180
}

local enabled = true
local holding = false
local savedHumanoid = nil
local savedAutoRotate = nil
local connections = {}

local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(connections, connection)
    return connection
end

local function getParts()
    local character = player.Character

    if not character then
        return nil, nil
    end

    return character:FindFirstChild("HumanoidRootPart"),
           character:FindFirstChildOfClass("Humanoid")
end

local function getClosest(root)
    local nearest = nil
    local nearestDistance = math.huge

    for _, other in ipairs(Players:GetPlayers()) do
        if other ~= player and other.Character then
            local humanoid =
                other.Character:FindFirstChildOfClass("Humanoid")

            local enemyRoot =
                other.Character:FindFirstChild("HumanoidRootPart")

            if humanoid and humanoid.Health > 0 and enemyRoot then
                local offset = enemyRoot.Position - root.Position

                local distance = Vector3.new(
                    offset.X, 0, offset.Z
                ).Magnitude

                if distance < nearestDistance then
                    nearestDistance = distance
                    nearest = enemyRoot
                end
            end
        end
    end

    return nearest
end

local function restore()
    holding = false

    if savedHumanoid
        and savedHumanoid.Parent
        and savedAutoRotate ~= nil then

        savedHumanoid.AutoRotate = savedAutoRotate
    end

    savedHumanoid = nil
    savedAutoRotate = nil
end

-- Commandes
connect(UIS.InputBegan, function(input, processed)
    if processed then
        return
    end

    if input.KeyCode == Enum.KeyCode.Y then
        enabled = not enabled
        if not enabled then
            restore()
        end
        return
    end

    -- F : tracking maintenu
    if enabled and input.KeyCode == Enum.KeyCode.F and not holding then
        holding = true

        local _, humanoid = getParts()

        if humanoid then
            savedHumanoid = humanoid
            savedAutoRotate = humanoid.AutoRotate
            humanoid.AutoRotate = false
        end
    end
end)

connect(UIS.InputEnded, function(input)
    if input.KeyCode == Enum.KeyCode.F then
        restore()
    end
end)

connect(player.CharacterRemoving, restore)

-- Prediction par vitesse
local function predictedDirection(myPosition, enemy, preshotMs)
    local enemyPosition = enemy.Position
    local velocity = enemy.AssemblyLinearVelocity

    local lead = preshotMs / 1000

    local predictedPosition = enemyPosition + Vector3.new(
        velocity.X * lead,
        0,
        velocity.Z * lead
    )

    local actual = Vector3.new(
        enemyPosition.X - myPosition.X,
        0,
        enemyPosition.Z - myPosition.Z
    )

    local predicted = Vector3.new(
        predictedPosition.X - myPosition.X,
        0,
        predictedPosition.Z - myPosition.Z
    )

    if actual.Magnitude < 0.05
        or predicted.Magnitude < 0.05 then
        return actual
    end

    local base = actual.Unit
    local aim = predicted.Unit

    local signedAngle = math.atan2(
        base:Cross(aim).Y,
        math.clamp(base:Dot(aim), -1, 1)
    )

    -- Angle maximum fixe : 180 degres
    signedAngle = math.clamp(
        signedAngle,
        -math.pi,
        math.pi
    )

    return CFrame.lookAt(Vector3.zero, base)
        * CFrame.Angles(0, signedAngle, 0)
        * Vector3.new(0, 0, -1)
end

local renderName = "PredictiveFaceLockV3_Render"

pcall(function()
    RunService:UnbindFromRenderStep(renderName)
end)

RunService:BindToRenderStep(
    renderName,
    Enum.RenderPriority.Character.Value + 2,
    function()
        if not enabled or not holding then
            return
        end

        local root, humanoid = getParts()

        if not root or not humanoid then
            return
        end

        -- Conserver le tracking meme en Shift Lock
        humanoid.AutoRotate = false

        local enemy = getClosest(root)

        if not enemy then
            return
        end

        local preshotMs = CONFIG.NeutralMs

        local direction = predictedDirection(
            root.Position,
            enemy,
            preshotMs
        )

        if direction.Magnitude > 0.001 then
            local position = root.Position

            root.CFrame = CFrame.lookAt(
                position,
                position + direction.Unit
            )
        end
    end
)

ENV.PredictiveFaceLockV3 = {
    Destroy = function()
        restore()

        RunService:UnbindFromRenderStep(renderName)

        for _, connection in ipairs(connections) do
            connection:Disconnect()
        end

        ENV.PredictiveFaceLockV3 = nil
    end
}
